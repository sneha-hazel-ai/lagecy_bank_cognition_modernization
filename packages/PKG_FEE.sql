CREATE OR REPLACE PACKAGE pkg_fee AS
TYPE t_fee_rec IS RECORD (
fee_id NUMBER, acct_id NUMBER, fee_typ VARCHAR2(20), fee_amt NUMBER,
fee_dt DATE, waived VARCHAR2(1), ref_id NUMBER
);
TYPE t_fee_tbl IS TABLE OF t_fee_rec INDEX BY BINARY_INTEGER;
TYPE t_sched_rec IS RECORD (
prod_id NUMBER, fee_typ VARCHAR2(20), fee_amt NUMBER, freq VARCHAR2(10),
min_bal_waiver NUMBER, avg_bal_waiver NUMBER
);
FUNCTION f_assess_fee(p_acct_id IN NUMBER, p_typ IN VARCHAR2, p_amt IN NUMBER, p_ref IN NUMBER DEFAULT NULL) RETURN NUMBER;
PROCEDURE p_waive_fee(p_fee_id IN NUMBER, p_reason IN VARCHAR2);
PROCEDURE p_refund_fee(p_fee_id IN NUMBER, p_reason IN VARCHAR2);
FUNCTION f_check_waiver(p_acct_id IN NUMBER, p_typ IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_get_fees(p_acct_id IN NUMBER, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN t_fee_tbl;
FUNCTION f_total_fees(p_acct_id IN NUMBER, p_days IN NUMBER DEFAULT 30) RETURN NUMBER;
FUNCTION f_total_fees_ytd(p_acct_id IN NUMBER) RETURN NUMBER;
PROCEDURE p_batch_monthly_fees;
PROCEDURE p_batch_od_cleanup;
PROCEDURE p_batch_nsf_process;
FUNCTION f_fee_schedule(p_prod_id IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
PROCEDURE p_add_fee_sched(p_prod_id IN NUMBER, p_typ IN VARCHAR2, p_amt IN NUMBER, p_freq IN VARCHAR2, p_min_waiver IN NUMBER DEFAULT NULL, p_avg_waiver IN NUMBER DEFAULT NULL);
PROCEDURE p_remove_fee_sched(p_prod_id IN NUMBER, p_typ IN VARCHAR2);
FUNCTION f_excess_fee_check(p_acct_id IN NUMBER) RETURN VARCHAR2;
PROCEDURE p_regulatory_fee_cap(p_acct_id IN NUMBER, p_typ IN VARCHAR2);
END pkg_fee;
/

CREATE OR REPLACE PACKAGE BODY pkg_fee AS

FUNCTION f_assess_fee(p_acct_id IN NUMBER, p_typ IN VARCHAR2, p_amt IN NUMBER, p_ref IN NUMBER DEFAULT NULL) RETURN NUMBER IS
v_id NUMBER;
v_waive VARCHAR2(1);
v_acct pkg_acct.t_acct_rec;
BEGIN
IF p_amt <= 0 THEN raise_application_error(-20851, 'Fee amount must be positive'); END IF;
v_acct := pkg_acct.f_get(p_acct_id);
IF v_acct.sts_cd NOT IN ('ACTIVE', 'DORMANT') THEN
raise_application_error(-20852, 'Cannot assess fee on non-active account');
END IF;
v_waive := f_check_waiver(p_acct_id, p_typ);
v_id := seq_fee_id.NEXTVAL;
INSERT INTO bnk_fee_txn (fee_id, acct_id, fee_typ, fee_amt, fee_dt, waived, ref_id, cre_dt)
VALUES (v_id, p_acct_id, p_typ, p_amt, SYSDATE, v_waive, p_ref, SYSDATE);
IF v_waive = 'N' THEN
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd, usr_id)
VALUES (seq_txn_id.NEXTVAL, p_acct_id, 'FEE', -p_amt, SYSDATE, SYSDATE, SYSDATE,
p_typ || ' fee', 'POSTED', NVL(pkg_util.g_usr, 'SYSTEM'));
UPDATE bnk_acct SET cur_bal = cur_bal - p_amt, avl_bal = avl_bal - p_amt, upd_dt = SYSDATE
WHERE acct_id = p_acct_id;
END IF;
pkg_util.p_log_aud('BNK_FEE_TXN', v_id, 'ASSESS',
'Fee assessed: ' || p_typ || ' amt=' || p_amt || ' waived=' || v_waive);
p_regulatory_fee_cap(p_acct_id, p_typ);
RETURN v_id;
END f_assess_fee;

PROCEDURE p_waive_fee(p_fee_id IN NUMBER, p_reason IN VARCHAR2) IS
v_acct NUMBER;
v_amt NUMBER;
v_waived VARCHAR2(1);
BEGIN
SELECT acct_id, fee_amt, waived INTO v_acct, v_amt, v_waived FROM bnk_fee_txn WHERE fee_id = p_fee_id;
IF v_waived = 'Y' THEN raise_application_error(-20853, 'Fee already waived'); END IF;
UPDATE bnk_fee_txn SET waived = 'Y' WHERE fee_id = p_fee_id;
UPDATE bnk_acct SET cur_bal = cur_bal + v_amt, avl_bal = avl_bal + v_amt, upd_dt = SYSDATE WHERE acct_id = v_acct;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd, usr_id)
VALUES (seq_txn_id.NEXTVAL, v_acct, 'FEE_WAIVE', v_amt, SYSDATE, SYSDATE, SYSDATE,
'Fee waived: ' || SUBSTR(p_reason, 1, 150), 'POSTED', pkg_util.g_usr);
pkg_util.p_log_aud('BNK_FEE_TXN', p_fee_id, 'WAIVE', 'Fee waived: ' || p_reason);
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20854, 'Fee not found');
END p_waive_fee;

PROCEDURE p_refund_fee(p_fee_id IN NUMBER, p_reason IN VARCHAR2) IS
v_acct NUMBER;
v_amt NUMBER;
v_waived VARCHAR2(1);
BEGIN
SELECT acct_id, fee_amt, waived INTO v_acct, v_amt, v_waived FROM bnk_fee_txn WHERE fee_id = p_fee_id;
IF v_waived = 'Y' THEN raise_application_error(-20855, 'Cannot refund waived fee'); END IF;
UPDATE bnk_acct SET cur_bal = cur_bal + v_amt, avl_bal = avl_bal + v_amt, upd_dt = SYSDATE WHERE acct_id = v_acct;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd, usr_id)
VALUES (seq_txn_id.NEXTVAL, v_acct, 'FEE_REFUND', v_amt, SYSDATE, SYSDATE, SYSDATE,
'Fee refund: ' || SUBSTR(p_reason, 1, 150), 'POSTED', pkg_util.g_usr);
INSERT INTO bnk_fee_txn (fee_id, acct_id, fee_typ, fee_amt, fee_dt, waived, ref_id, cre_dt)
VALUES (seq_fee_id.NEXTVAL, v_acct, 'REFUND', -v_amt, SYSDATE, 'N', p_fee_id, SYSDATE);
pkg_util.p_log_aud('BNK_FEE_TXN', p_fee_id, 'REFUND', 'Fee refunded: ' || p_reason);
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20856, 'Fee not found');
END p_refund_fee;

FUNCTION f_check_waiver(p_acct_id IN NUMBER, p_typ IN VARCHAR2) RETURN VARCHAR2 IS
v_prod_id NUMBER;
v_min_waiver NUMBER;
v_avg_waiver NUMBER;
v_cur_bal NUMBER;
v_avg_bal NUMBER;
BEGIN
SELECT prod_id, cur_bal INTO v_prod_id, v_cur_bal FROM bnk_acct WHERE acct_id = p_acct_id;
BEGIN
SELECT TO_NUMBER(SUBSTR(lkp_val, INSTR(lkp_val, 'MIN:') + 4, INSTR(lkp_val, ':', INSTR(lkp_val, 'MIN:') + 4) - INSTR(lkp_val, 'MIN:') - 4)),
TO_NUMBER(SUBSTR(lkp_val, INSTR(lkp_val, 'AVG:') + 4))
INTO v_min_waiver, v_avg_waiver
FROM bnk_lkp WHERE lkp_typ = 'FEE_WAIVER' AND lkp_cd = v_prod_id || ':' || p_typ AND is_active = 'Y';
EXCEPTION WHEN OTHERS THEN v_min_waiver := NULL; v_avg_waiver := NULL;
END;
IF v_min_waiver IS NOT NULL AND v_cur_bal >= v_min_waiver THEN RETURN 'Y'; END IF;
IF v_avg_waiver IS NOT NULL THEN
v_avg_bal := pkg_acct.f_avg_bal(p_acct_id, 30);
IF v_avg_bal >= v_avg_waiver THEN RETURN 'Y'; END IF;
END IF;
SELECT COUNT(*) INTO v_prod_id FROM bnk_loan l JOIN bnk_acct a ON a.cust_id = l.cust_id
WHERE a.acct_id = p_acct_id AND l.sts_cd = 'ACTIVE';
IF v_prod_id > 0 AND p_typ = 'MNTH_MAINT' THEN RETURN 'Y'; END IF;
RETURN 'N';
END f_check_waiver;

FUNCTION f_get_fees(p_acct_id IN NUMBER, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN t_fee_tbl IS
v_tbl t_fee_tbl;
v_idx NUMBER := 0;
CURSOR c_fees IS
SELECT fee_id, acct_id, fee_typ, fee_amt, fee_dt, waived, ref_id
FROM bnk_fee_txn WHERE acct_id = p_acct_id
AND (p_from_dt IS NULL OR fee_dt >= p_from_dt)
AND (p_to_dt IS NULL OR fee_dt <= p_to_dt)
ORDER BY fee_dt DESC;
BEGIN
FOR r IN c_fees LOOP
v_idx := v_idx + 1;
v_tbl(v_idx).fee_id := r.fee_id;
v_tbl(v_idx).acct_id := r.acct_id;
v_tbl(v_idx).fee_typ := r.fee_typ;
v_tbl(v_idx).fee_amt := r.fee_amt;
v_tbl(v_idx).fee_dt := r.fee_dt;
v_tbl(v_idx).waived := r.waived;
v_tbl(v_idx).ref_id := r.ref_id;
EXIT WHEN v_idx >= 200;
END LOOP;
RETURN v_tbl;
END f_get_fees;

FUNCTION f_total_fees(p_acct_id IN NUMBER, p_days IN NUMBER DEFAULT 30) RETURN NUMBER IS
v_tot NUMBER;
BEGIN
SELECT NVL(SUM(fee_amt), 0) INTO v_tot FROM bnk_fee_txn
WHERE acct_id = p_acct_id AND waived = 'N' AND fee_dt >= SYSDATE - p_days AND fee_amt > 0;
RETURN v_tot;
END f_total_fees;

FUNCTION f_total_fees_ytd(p_acct_id IN NUMBER) RETURN NUMBER IS
v_tot NUMBER;
BEGIN
SELECT NVL(SUM(fee_amt), 0) INTO v_tot FROM bnk_fee_txn
WHERE acct_id = p_acct_id AND waived = 'N' AND fee_dt >= TRUNC(SYSDATE, 'YYYY') AND fee_amt > 0;
RETURN v_tot;
END f_total_fees_ytd;

PROCEDURE p_batch_monthly_fees IS
CURSOR c_accts IS
SELECT a.acct_id, a.prod_id, a.cur_bal, p.mnth_fee, p.min_bal
FROM bnk_acct a JOIN bnk_prod p ON p.prod_id = a.prod_id
WHERE a.sts_cd = 'ACTIVE' AND p.mnth_fee > 0
AND (a.last_stmt_dt IS NULL OR a.last_stmt_dt < ADD_MONTHS(SYSDATE, -1));
v_cnt NUMBER := 0;
v_waived NUMBER := 0;
v_fee_id NUMBER;
BEGIN
FOR r IN c_accts LOOP
v_fee_id := f_assess_fee(r.acct_id, 'MNTH_MAINT', r.mnth_fee);
DECLARE
v_w VARCHAR2(1);
BEGIN
SELECT waived INTO v_w FROM bnk_fee_txn WHERE fee_id = v_fee_id;
IF v_w = 'Y' THEN v_waived := v_waived + 1; END IF;
EXCEPTION WHEN OTHERS THEN NULL;
END;
v_cnt := v_cnt + 1;
IF MOD(v_cnt, 200) = 0 THEN COMMIT; END IF;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_FEE', NULL, 'BATCH_MONTHLY', 'Monthly fees: assessed=' || v_cnt || ' waived=' || v_waived);
END p_batch_monthly_fees;

PROCEDURE p_batch_od_cleanup IS
CURSOR c_od IS
SELECT acct_id, cur_bal FROM bnk_acct WHERE cur_bal < 0 AND sts_cd = 'ACTIVE'
AND last_txn_dt < SYSDATE - 45;
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_od LOOP
IF ABS(r.cur_bal) < 25 THEN
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, r.acct_id, 'WRITEOFF', -r.cur_bal, SYSDATE, SYSDATE, SYSDATE,
'Small balance write-off', 'POSTED');
UPDATE bnk_acct SET cur_bal = 0, avl_bal = 0, upd_dt = SYSDATE WHERE acct_id = r.acct_id;
v_cnt := v_cnt + 1;
ELSE
pkg_util.p_gen_alert('OD_EXTENDED', 'MEDIUM',
'Extended overdraft: acct=' || r.acct_id || ' bal=' || r.cur_bal || ' days=45+', 'ACCT', r.acct_id);
END IF;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_FEE', NULL, 'OD_CLEANUP', 'OD cleanup: written off=' || v_cnt);
END p_batch_od_cleanup;

PROCEDURE p_batch_nsf_process IS
CURSOR c_pend IS
SELECT txn_id, acct_id, txn_amt FROM bnk_txn
WHERE sts_cd = 'PENDING' AND txn_amt < 0 AND txn_dt < SYSDATE - 1;
v_avl NUMBER;
v_cnt_posted NUMBER := 0;
v_cnt_nsf NUMBER := 0;
BEGIN
FOR r IN c_pend LOOP
SELECT avl_bal INTO v_avl FROM bnk_acct WHERE acct_id = r.acct_id;
IF v_avl + r.txn_amt >= 0 THEN
UPDATE bnk_txn SET sts_cd = 'POSTED', post_dt = SYSDATE WHERE txn_id = r.txn_id;
UPDATE bnk_acct SET cur_bal = cur_bal + r.txn_amt, avl_bal = avl_bal + r.txn_amt WHERE acct_id = r.acct_id;
v_cnt_posted := v_cnt_posted + 1;
ELSE
UPDATE bnk_txn SET sts_cd = 'NSF', descr = descr || ' [NSF]' WHERE txn_id = r.txn_id;
DECLARE v_dummy NUMBER;
BEGIN v_dummy := f_assess_fee(r.acct_id, 'NSF_FEE', 35, r.txn_id); END;
v_cnt_nsf := v_cnt_nsf + 1;
END IF;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_FEE', NULL, 'NSF_BATCH', 'NSF batch: posted=' || v_cnt_posted || ' nsf=' || v_cnt_nsf);
END p_batch_nsf_process;

FUNCTION f_fee_schedule(p_prod_id IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT p.prod_id, p.prod_nm, p.mnth_fee, p.od_fee, p.nsf_fee, p.min_bal
FROM bnk_prod p WHERE p.is_active = 'Y' AND (p_prod_id IS NULL OR p.prod_id = p_prod_id)
ORDER BY p.prod_typ, p.prod_nm;
RETURN v_rc;
END f_fee_schedule;

PROCEDURE p_add_fee_sched(p_prod_id IN NUMBER, p_typ IN VARCHAR2, p_amt IN NUMBER, p_freq IN VARCHAR2, p_min_waiver IN NUMBER DEFAULT NULL, p_avg_waiver IN NUMBER DEFAULT NULL) IS
BEGIN
INSERT INTO bnk_lkp (lkp_typ, lkp_cd, lkp_val, lkp_desc, is_active, cre_dt)
VALUES ('FEE_WAIVER', p_prod_id || ':' || p_typ,
'MIN:' || NVL(p_min_waiver, 0) || ':AVG:' || NVL(p_avg_waiver, 0),
'Fee schedule: ' || p_typ || ' amt=' || p_amt || ' freq=' || p_freq, 'Y', SYSDATE);
COMMIT;
END p_add_fee_sched;

PROCEDURE p_remove_fee_sched(p_prod_id IN NUMBER, p_typ IN VARCHAR2) IS
BEGIN
UPDATE bnk_lkp SET is_active = 'N', upd_dt = SYSDATE
WHERE lkp_typ = 'FEE_WAIVER' AND lkp_cd = p_prod_id || ':' || p_typ;
COMMIT;
END p_remove_fee_sched;

FUNCTION f_excess_fee_check(p_acct_id IN NUMBER) RETURN VARCHAR2 IS
v_od_cnt NUMBER;
v_nsf_cnt NUMBER;
BEGIN
SELECT COUNT(*) INTO v_od_cnt FROM bnk_fee_txn
WHERE acct_id = p_acct_id AND fee_typ = 'OD_FEE' AND fee_dt >= SYSDATE - 1 AND waived = 'N';
IF v_od_cnt >= 4 THEN RETURN 'OD_CAP_REACHED'; END IF;
SELECT COUNT(*) INTO v_nsf_cnt FROM bnk_fee_txn
WHERE acct_id = p_acct_id AND fee_typ = 'NSF_FEE' AND fee_dt >= SYSDATE - 1 AND waived = 'N';
IF v_nsf_cnt >= 4 THEN RETURN 'NSF_CAP_REACHED'; END IF;
RETURN 'OK';
END f_excess_fee_check;

PROCEDURE p_regulatory_fee_cap(p_acct_id IN NUMBER, p_typ IN VARCHAR2) IS
v_chk VARCHAR2(20);
v_last_id NUMBER;
BEGIN
v_chk := f_excess_fee_check(p_acct_id);
IF v_chk LIKE '%CAP_REACHED%' THEN
SELECT MAX(fee_id) INTO v_last_id FROM bnk_fee_txn
WHERE acct_id = p_acct_id AND fee_typ = p_typ AND fee_dt >= SYSDATE - 1;
IF v_last_id IS NOT NULL THEN
p_waive_fee(v_last_id, 'Regulatory fee cap - max 4/day');
pkg_util.p_gen_alert('FEE_CAP', 'INFO',
'Fee cap applied: acct=' || p_acct_id || ' type=' || p_typ, 'ACCT', p_acct_id);
END IF;
END IF;
EXCEPTION
WHEN OTHERS THEN NULL;
END p_regulatory_fee_cap;

END pkg_fee;
/

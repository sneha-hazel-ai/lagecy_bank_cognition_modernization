CREATE OR REPLACE PACKAGE pkg_acct AS
TYPE t_acct_rec IS RECORD (
acct_id NUMBER, acct_no VARCHAR2(20), acct_typ VARCHAR2(20), cust_id NUMBER,
prod_id NUMBER, br_id NUMBER, cur_bal NUMBER, avl_bal NUMBER, hold_amt NUMBER,
int_rt NUMBER, od_limit NUMBER, sts_cd VARCHAR2(10), open_dt DATE, close_dt DATE,
last_txn_dt DATE, int_accrued NUMBER, ytd_int NUMBER
);
FUNCTION f_open(
p_cust_id IN NUMBER, p_prod_id IN NUMBER, p_typ IN VARCHAR2,
p_init_dep IN NUMBER DEFAULT 0, p_br IN NUMBER DEFAULT NULL
) RETURN NUMBER;
PROCEDURE p_close(p_acct_id IN NUMBER);
PROCEDURE p_freeze(p_acct_id IN NUMBER, p_reason IN VARCHAR2);
PROCEDURE p_unfreeze(p_acct_id IN NUMBER);
FUNCTION f_get(p_acct_id IN NUMBER) RETURN t_acct_rec;
FUNCTION f_get_by_no(p_acct_no IN VARCHAR2) RETURN t_acct_rec;
PROCEDURE p_update_bal(p_acct_id IN NUMBER, p_amt IN NUMBER, p_typ IN VARCHAR2);
PROCEDURE p_add_hold(p_acct_id IN NUMBER, p_amt IN NUMBER, p_typ IN VARCHAR2, p_days IN NUMBER DEFAULT 5, p_reason IN VARCHAR2 DEFAULT NULL);
PROCEDURE p_rel_hold(p_hold_id IN NUMBER);
PROCEDURE p_rel_holds_exp(p_acct_id IN NUMBER);
PROCEDURE p_stop_pmt(p_acct_id IN NUMBER, p_chk_from IN VARCHAR2, p_chk_to IN VARCHAR2 DEFAULT NULL, p_payee IN VARCHAR2 DEFAULT NULL, p_amt IN NUMBER DEFAULT NULL);
FUNCTION f_chk_stop(p_acct_id IN NUMBER, p_chk_no IN VARCHAR2, p_payee IN VARCHAR2 DEFAULT NULL, p_amt IN NUMBER DEFAULT NULL) RETURN VARCHAR2;
FUNCTION f_get_txns(p_acct_id IN NUMBER, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR;
PROCEDURE p_calc_avl_bal(p_acct_id IN NUMBER);
FUNCTION f_avg_bal(p_acct_id IN NUMBER, p_days IN NUMBER DEFAULT 30) RETURN NUMBER;
PROCEDURE p_dormant_chk(p_acct_id IN NUMBER);
PROCEDURE p_batch_dormant;
PROCEDURE p_batch_escheat;
PROCEDURE p_chg_prod(p_acct_id IN NUMBER, p_new_prod IN NUMBER);
END pkg_acct;
/

CREATE OR REPLACE PACKAGE BODY pkg_acct AS

FUNCTION f_open(
p_cust_id IN NUMBER, p_prod_id IN NUMBER, p_typ IN VARCHAR2,
p_init_dep IN NUMBER DEFAULT 0, p_br IN NUMBER DEFAULT NULL
) RETURN NUMBER IS
v_id NUMBER;
v_no VARCHAR2(20);
v_cust pkg_cust.t_cust_rec;
v_min_bal NUMBER;
v_int_rt NUMBER;
BEGIN
v_cust := pkg_cust.f_get(p_cust_id);
IF v_cust.sts_cd != 'ACTIVE' THEN
raise_application_error(-20201, 'Customer not active');
END IF;
IF v_cust.cip_sts NOT IN ('VERIFIED','PENDING') THEN
raise_application_error(-20202, 'CIP verification required');
END IF;
IF p_typ NOT IN ('DDA','SAV','MMA','CD') THEN
raise_application_error(-20203, 'Invalid account type: ' || p_typ);
END IF;
BEGIN
SELECT int_rt, min_bal INTO v_int_rt, v_min_bal FROM bnk_prod WHERE prod_id = p_prod_id AND is_active = 'Y';
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20204, 'Product not found or inactive');
END;
IF p_init_dep < v_min_bal THEN
raise_application_error(-20205, 'Initial deposit ' || p_init_dep || ' below minimum ' || v_min_bal);
END IF;
v_id := seq_acct_id.NEXTVAL;
v_no := pkg_util.f_gen_acct_no(p_typ);
INSERT INTO bnk_acct (acct_id, acct_no, acct_typ, cust_id, prod_id, br_id, cur_bal, avl_bal,
hold_amt, int_rt, od_limit, sts_cd, open_dt, cre_dt, cre_usr)
VALUES (v_id, v_no, p_typ, p_cust_id, p_prod_id, NVL(p_br, pkg_util.g_br),
p_init_dep, p_init_dep, 0, v_int_rt, CASE WHEN p_typ = 'DDA' THEN 500 ELSE 0 END,
'ACTIVE', SYSDATE, SYSDATE, pkg_util.g_usr);
IF p_init_dep > 0 THEN
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd, br_id, usr_id)
VALUES (seq_txn_id.NEXTVAL, v_id, 'DEP', p_init_dep, SYSDATE, SYSDATE, SYSDATE, 'Opening deposit', 'POSTED',
NVL(p_br, pkg_util.g_br), pkg_util.g_usr);
END IF;
pkg_util.p_log_aud('BNK_ACCT', v_id, 'OPEN', 'Account opened: ' || v_no || ' type=' || p_typ || ' dep=' || p_init_dep);
RETURN v_id;
END f_open;

PROCEDURE p_close(p_acct_id IN NUMBER) IS
v_rec t_acct_rec;
v_hold_cnt NUMBER;
BEGIN
v_rec := f_get(p_acct_id);
IF v_rec.sts_cd = 'CLOSED' THEN
raise_application_error(-20210, 'Account already closed');
END IF;
SELECT COUNT(*) INTO v_hold_cnt FROM bnk_acct_hold WHERE acct_id = p_acct_id AND sts_cd = 'ACTIVE';
IF v_hold_cnt > 0 THEN
raise_application_error(-20211, 'Cannot close account with active holds');
END IF;
IF v_rec.cur_bal != 0 THEN
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd, usr_id)
VALUES (seq_txn_id.NEXTVAL, p_acct_id, 'WD', -v_rec.cur_bal, SYSDATE, SYSDATE, SYSDATE,
'Closing balance withdrawal', 'POSTED', pkg_util.g_usr);
END IF;
UPDATE bnk_acct SET sts_cd = 'CLOSED', close_dt = SYSDATE, cur_bal = 0, avl_bal = 0,
upd_dt = SYSDATE, upd_usr = pkg_util.g_usr WHERE acct_id = p_acct_id;
pkg_util.p_log_aud('BNK_ACCT', p_acct_id, 'CLOSE', 'Account closed, final bal=' || v_rec.cur_bal);
END p_close;

PROCEDURE p_freeze(p_acct_id IN NUMBER, p_reason IN VARCHAR2) IS
BEGIN
UPDATE bnk_acct SET sts_cd = 'FROZEN', upd_dt = SYSDATE, upd_usr = pkg_util.g_usr
WHERE acct_id = p_acct_id AND sts_cd = 'ACTIVE';
IF SQL%ROWCOUNT = 0 THEN raise_application_error(-20212, 'Cannot freeze account'); END IF;
pkg_util.p_log_aud('BNK_ACCT', p_acct_id, 'FREEZE', 'Frozen: ' || p_reason);
pkg_util.p_gen_alert('ACCT_FREEZE', 'HIGH', 'Account ' || p_acct_id || ' frozen: ' || p_reason, 'ACCT', p_acct_id);
END p_freeze;

PROCEDURE p_unfreeze(p_acct_id IN NUMBER) IS
BEGIN
UPDATE bnk_acct SET sts_cd = 'ACTIVE', upd_dt = SYSDATE, upd_usr = pkg_util.g_usr
WHERE acct_id = p_acct_id AND sts_cd = 'FROZEN';
IF SQL%ROWCOUNT = 0 THEN raise_application_error(-20213, 'Cannot unfreeze'); END IF;
pkg_util.p_log_aud('BNK_ACCT', p_acct_id, 'UNFREEZE', 'Account unfrozen');
END p_unfreeze;

FUNCTION f_get(p_acct_id IN NUMBER) RETURN t_acct_rec IS
v_rec t_acct_rec;
BEGIN
SELECT acct_id, acct_no, acct_typ, cust_id, prod_id, br_id, cur_bal, avl_bal,
hold_amt, int_rt, od_limit, sts_cd, open_dt, close_dt, last_txn_dt, int_accrued, ytd_int
INTO v_rec.acct_id, v_rec.acct_no, v_rec.acct_typ, v_rec.cust_id, v_rec.prod_id,
v_rec.br_id, v_rec.cur_bal, v_rec.avl_bal, v_rec.hold_amt, v_rec.int_rt,
v_rec.od_limit, v_rec.sts_cd, v_rec.open_dt, v_rec.close_dt, v_rec.last_txn_dt,
v_rec.int_accrued, v_rec.ytd_int
FROM bnk_acct WHERE acct_id = p_acct_id;
RETURN v_rec;
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20214, 'Account not found: ' || p_acct_id);
END f_get;

FUNCTION f_get_by_no(p_acct_no IN VARCHAR2) RETURN t_acct_rec IS
v_id NUMBER;
BEGIN
SELECT acct_id INTO v_id FROM bnk_acct WHERE acct_no = p_acct_no;
RETURN f_get(v_id);
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20215, 'Account not found: ' || p_acct_no);
END f_get_by_no;

PROCEDURE p_update_bal(p_acct_id IN NUMBER, p_amt IN NUMBER, p_typ IN VARCHAR2) IS
v_rec t_acct_rec;
v_new_bal NUMBER;
BEGIN
SELECT acct_id, acct_no, acct_typ, cust_id, prod_id, br_id, cur_bal, avl_bal,
hold_amt, int_rt, od_limit, sts_cd, open_dt, close_dt, last_txn_dt, int_accrued, ytd_int
INTO v_rec.acct_id, v_rec.acct_no, v_rec.acct_typ, v_rec.cust_id, v_rec.prod_id,
v_rec.br_id, v_rec.cur_bal, v_rec.avl_bal, v_rec.hold_amt, v_rec.int_rt,
v_rec.od_limit, v_rec.sts_cd, v_rec.open_dt, v_rec.close_dt, v_rec.last_txn_dt,
v_rec.int_accrued, v_rec.ytd_int
FROM bnk_acct WHERE acct_id = p_acct_id FOR UPDATE NOWAIT;
v_new_bal := v_rec.cur_bal + p_amt;
IF p_amt < 0 AND v_new_bal < (-1 * v_rec.od_limit) THEN
raise_application_error(-20216, 'Insufficient funds. Balance=' || v_rec.cur_bal || ' OD limit=' || v_rec.od_limit);
END IF;
UPDATE bnk_acct SET cur_bal = v_new_bal,
avl_bal = v_new_bal - hold_amt,
last_txn_dt = SYSDATE,
upd_dt = SYSDATE
WHERE acct_id = p_acct_id;
IF v_new_bal < 0 AND v_rec.cur_bal >= 0 THEN
INSERT INTO bnk_fee_txn (fee_id, acct_id, fee_typ, fee_amt, fee_dt)
VALUES (seq_fee_id.NEXTVAL, p_acct_id, 'OD_FEE', 35, SYSDATE);
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, p_acct_id, 'OD_FEE', -35, SYSDATE, SYSDATE, SYSDATE, 'Overdraft fee', 'POSTED');
UPDATE bnk_acct SET cur_bal = cur_bal - 35, avl_bal = avl_bal - 35 WHERE acct_id = p_acct_id;
pkg_util.p_gen_alert('OD', 'MEDIUM', 'Overdraft on acct ' || p_acct_id, 'ACCT', p_acct_id);
END IF;
END p_update_bal;

PROCEDURE p_add_hold(p_acct_id IN NUMBER, p_amt IN NUMBER, p_typ IN VARCHAR2, p_days IN NUMBER DEFAULT 5, p_reason IN VARCHAR2 DEFAULT NULL) IS
v_id NUMBER;
BEGIN
v_id := seq_hold_id.NEXTVAL;
INSERT INTO bnk_acct_hold (hold_id, acct_id, hold_typ, hold_amt, eff_dt, exp_dt, sts_cd, reason, cre_dt, cre_usr)
VALUES (v_id, p_acct_id, p_typ, p_amt, SYSDATE, SYSDATE + p_days, 'ACTIVE', p_reason, SYSDATE, pkg_util.g_usr);
UPDATE bnk_acct SET hold_amt = hold_amt + p_amt, avl_bal = avl_bal - p_amt, upd_dt = SYSDATE
WHERE acct_id = p_acct_id;
pkg_util.p_log_aud('BNK_ACCT_HOLD', v_id, 'INSERT', 'Hold placed: ' || p_amt || ' type=' || p_typ);
END p_add_hold;

PROCEDURE p_rel_hold(p_hold_id IN NUMBER) IS
v_acct NUMBER;
v_amt NUMBER;
BEGIN
SELECT acct_id, hold_amt INTO v_acct, v_amt FROM bnk_acct_hold WHERE hold_id = p_hold_id AND sts_cd = 'ACTIVE';
UPDATE bnk_acct_hold SET sts_cd = 'RELEASED' WHERE hold_id = p_hold_id;
UPDATE bnk_acct SET hold_amt = GREATEST(hold_amt - v_amt, 0), avl_bal = avl_bal + v_amt, upd_dt = SYSDATE
WHERE acct_id = v_acct;
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20217, 'Hold not found or already released');
END p_rel_hold;

PROCEDURE p_rel_holds_exp(p_acct_id IN NUMBER) IS
CURSOR c_exp IS SELECT hold_id FROM bnk_acct_hold WHERE acct_id = p_acct_id AND sts_cd = 'ACTIVE' AND exp_dt <= SYSDATE;
BEGIN
FOR r IN c_exp LOOP
p_rel_hold(r.hold_id);
END LOOP;
END p_rel_holds_exp;

PROCEDURE p_stop_pmt(p_acct_id IN NUMBER, p_chk_from IN VARCHAR2, p_chk_to IN VARCHAR2 DEFAULT NULL, p_payee IN VARCHAR2 DEFAULT NULL, p_amt IN NUMBER DEFAULT NULL) IS
v_id NUMBER;
BEGIN
v_id := seq_stop_id.NEXTVAL;
INSERT INTO bnk_stop_pmt (stop_id, acct_id, chk_no_from, chk_no_to, payee, amt, eff_dt, exp_dt, sts_cd, fee_amt, cre_dt, cre_usr)
VALUES (v_id, p_acct_id, p_chk_from, NVL(p_chk_to, p_chk_from), p_payee, p_amt, SYSDATE, ADD_MONTHS(SYSDATE, 6), 'ACTIVE', 30, SYSDATE, pkg_util.g_usr);
INSERT INTO bnk_fee_txn (fee_id, acct_id, fee_typ, fee_amt, fee_dt, ref_id)
VALUES (seq_fee_id.NEXTVAL, p_acct_id, 'STOP_PMT', 30, SYSDATE, v_id);
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, p_acct_id, 'FEE', -30, SYSDATE, SYSDATE, SYSDATE, 'Stop payment fee', 'POSTED');
p_update_bal(p_acct_id, -30, 'FEE');
pkg_util.p_log_aud('BNK_STOP_PMT', v_id, 'INSERT', 'Stop payment: chk ' || p_chk_from || '-' || NVL(p_chk_to, p_chk_from));
END p_stop_pmt;

FUNCTION f_chk_stop(p_acct_id IN NUMBER, p_chk_no IN VARCHAR2, p_payee IN VARCHAR2 DEFAULT NULL, p_amt IN NUMBER DEFAULT NULL) RETURN VARCHAR2 IS
v_cnt NUMBER;
BEGIN
SELECT COUNT(*) INTO v_cnt FROM bnk_stop_pmt
WHERE acct_id = p_acct_id AND sts_cd = 'ACTIVE' AND exp_dt > SYSDATE
AND p_chk_no BETWEEN chk_no_from AND NVL(chk_no_to, chk_no_from)
AND (payee IS NULL OR UPPER(payee) = UPPER(p_payee))
AND (amt IS NULL OR amt = p_amt);
IF v_cnt > 0 THEN RETURN 'Y'; ELSE RETURN 'N'; END IF;
END f_chk_stop;

FUNCTION f_get_txns(p_acct_id IN NUMBER, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT txn_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, ref_no, descr, sts_cd
FROM bnk_txn WHERE acct_id = p_acct_id
AND (p_from_dt IS NULL OR txn_dt >= p_from_dt)
AND (p_to_dt IS NULL OR txn_dt <= p_to_dt)
ORDER BY txn_dt DESC, txn_id DESC;
RETURN v_rc;
END f_get_txns;

PROCEDURE p_calc_avl_bal(p_acct_id IN NUMBER) IS
v_cur NUMBER;
v_holds NUMBER;
BEGIN
SELECT cur_bal INTO v_cur FROM bnk_acct WHERE acct_id = p_acct_id;
SELECT NVL(SUM(hold_amt), 0) INTO v_holds FROM bnk_acct_hold WHERE acct_id = p_acct_id AND sts_cd = 'ACTIVE';
UPDATE bnk_acct SET avl_bal = v_cur - v_holds, hold_amt = v_holds, upd_dt = SYSDATE WHERE acct_id = p_acct_id;
END p_calc_avl_bal;

FUNCTION f_avg_bal(p_acct_id IN NUMBER, p_days IN NUMBER DEFAULT 30) RETURN NUMBER IS
v_avg NUMBER;
BEGIN
SELECT AVG(running_bal) INTO v_avg FROM (
SELECT cur_bal + NVL((SELECT SUM(CASE WHEN t2.txn_dt > t1.txn_dt THEN t2.txn_amt ELSE 0 END)
FROM bnk_txn t2 WHERE t2.acct_id = p_acct_id AND t2.sts_cd = 'POSTED'), 0) AS running_bal
FROM bnk_txn t1 WHERE t1.acct_id = p_acct_id AND t1.txn_dt > SYSDATE - p_days AND t1.sts_cd = 'POSTED'
);
RETURN NVL(v_avg, 0);
END f_avg_bal;

PROCEDURE p_dormant_chk(p_acct_id IN NUMBER) IS
v_last DATE;
BEGIN
SELECT last_txn_dt INTO v_last FROM bnk_acct WHERE acct_id = p_acct_id;
IF v_last IS NOT NULL AND v_last < SYSDATE - 365 THEN
UPDATE bnk_acct SET sts_cd = 'DORMANT', upd_dt = SYSDATE WHERE acct_id = p_acct_id AND sts_cd = 'ACTIVE';
IF SQL%ROWCOUNT > 0 THEN
pkg_util.p_log_aud('BNK_ACCT', p_acct_id, 'DORMANT', 'Account marked dormant, last txn: ' || TO_CHAR(v_last, 'MM/DD/YYYY'));
END IF;
END IF;
END p_dormant_chk;

PROCEDURE p_batch_dormant IS
CURSOR c_accts IS SELECT acct_id FROM bnk_acct WHERE sts_cd = 'ACTIVE' AND last_txn_dt < SYSDATE - 365;
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_accts LOOP
p_dormant_chk(r.acct_id);
v_cnt := v_cnt + 1;
END LOOP;
pkg_util.p_log_aud('BNK_ACCT', NULL, 'BATCH', 'Dormant check completed: ' || v_cnt || ' accounts');
END p_batch_dormant;

PROCEDURE p_batch_escheat IS
CURSOR c_esc IS SELECT acct_id, cur_bal, cust_id FROM bnk_acct
WHERE sts_cd = 'DORMANT' AND last_txn_dt < SYSDATE - (365 * 3) AND cur_bal > 0;
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_esc LOOP
UPDATE bnk_acct SET sts_cd = 'ESCHEATED', cur_bal = 0, avl_bal = 0, upd_dt = SYSDATE
WHERE acct_id = r.acct_id;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, r.acct_id, 'ESCHEAT', -r.cur_bal, SYSDATE, SYSDATE, SYSDATE, 'Escheatment to state', 'POSTED');
v_cnt := v_cnt + 1;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_ACCT', NULL, 'ESCHEAT', 'Escheated ' || v_cnt || ' accounts');
END p_batch_escheat;

PROCEDURE p_chg_prod(p_acct_id IN NUMBER, p_new_prod IN NUMBER) IS
v_old_prod NUMBER;
BEGIN
SELECT prod_id INTO v_old_prod FROM bnk_acct WHERE acct_id = p_acct_id;
UPDATE bnk_acct SET prod_id = p_new_prod, upd_dt = SYSDATE, upd_usr = pkg_util.g_usr WHERE acct_id = p_acct_id;
pkg_util.p_log_aud('BNK_ACCT', p_acct_id, 'CHG_PROD', 'Product changed', TO_CHAR(v_old_prod), TO_CHAR(p_new_prod));
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20218, 'Account not found');
END p_chg_prod;

END pkg_acct;
/

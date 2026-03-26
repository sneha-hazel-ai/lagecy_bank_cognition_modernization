CREATE OR REPLACE PACKAGE pkg_txn AS
FUNCTION f_deposit(p_acct_id IN NUMBER, p_amt IN NUMBER, p_descr IN VARCHAR2 DEFAULT NULL, p_ref IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;
FUNCTION f_withdraw(p_acct_id IN NUMBER, p_amt IN NUMBER, p_descr IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;
FUNCTION f_transfer(p_from_acct IN NUMBER, p_to_acct IN NUMBER, p_amt IN NUMBER, p_descr IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;
FUNCTION f_chk_dep(p_acct_id IN NUMBER, p_amt IN NUMBER, p_chk_no IN VARCHAR2, p_drawn_on IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;
FUNCTION f_cash_dep(p_acct_id IN NUMBER, p_amt IN NUMBER) RETURN NUMBER;
PROCEDURE p_void(p_txn_id IN NUMBER, p_reason IN VARCHAR2);
PROCEDURE p_reverse(p_txn_id IN NUMBER, p_reason IN VARCHAR2);
FUNCTION f_get(p_txn_id IN NUMBER) RETURN SYS_REFCURSOR;
FUNCTION f_search(p_acct_id IN NUMBER DEFAULT NULL, p_typ IN VARCHAR2 DEFAULT NULL, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL, p_min_amt IN NUMBER DEFAULT NULL, p_max_amt IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
PROCEDURE p_ctr_check(p_acct_id IN NUMBER, p_amt IN NUMBER, p_typ IN VARCHAR2);
FUNCTION f_daily_total(p_acct_id IN NUMBER, p_dt IN DATE DEFAULT SYSDATE) RETURN NUMBER;
PROCEDURE p_memo_post(p_acct_id IN NUMBER, p_amt IN NUMBER, p_descr IN VARCHAR2);
PROCEDURE p_post_batch(p_batch_id IN NUMBER);
END pkg_txn;
/

CREATE OR REPLACE PACKAGE BODY pkg_txn AS

FUNCTION f_create_txn(
p_acct_id IN NUMBER, p_typ IN VARCHAR2, p_amt IN NUMBER,
p_descr IN VARCHAR2, p_ref IN VARCHAR2 DEFAULT NULL, p_post IN VARCHAR2 DEFAULT 'Y'
) RETURN NUMBER IS
v_id NUMBER;
v_acct pkg_acct.t_acct_rec;
v_eff_dt DATE;
BEGIN
v_acct := pkg_acct.f_get(p_acct_id);
IF v_acct.sts_cd NOT IN ('ACTIVE','DORMANT') THEN
raise_application_error(-20301, 'Account not active. Status=' || v_acct.sts_cd);
END IF;
IF v_acct.sts_cd = 'FROZEN' AND p_typ NOT IN ('INT','FEE') THEN
raise_application_error(-20302, 'Account is frozen');
END IF;
v_eff_dt := CASE WHEN pkg_util.f_is_bus_day(SYSDATE) = 'Y' THEN SYSDATE ELSE pkg_util.f_next_bus_day(SYSDATE) END;
v_id := seq_txn_id.NEXTVAL;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, ref_no, descr, sts_cd, br_id, usr_id)
VALUES (v_id, p_acct_id, p_typ, p_amt, SYSDATE,
CASE WHEN p_post = 'Y' THEN SYSDATE ELSE NULL END,
v_eff_dt, p_ref, SUBSTR(p_descr, 1, 200),
CASE WHEN p_post = 'Y' THEN 'POSTED' ELSE 'PENDING' END,
pkg_util.g_br, pkg_util.g_usr);
IF p_post = 'Y' THEN
pkg_acct.p_update_bal(p_acct_id, p_amt, p_typ);
END IF;
IF ABS(p_amt) >= 10000 AND p_typ IN ('CASH_DEP','CASH_WD','DEP','WD') THEN
p_ctr_check(p_acct_id, ABS(p_amt), p_typ);
END IF;
RETURN v_id;
END f_create_txn;

FUNCTION f_deposit(p_acct_id IN NUMBER, p_amt IN NUMBER, p_descr IN VARCHAR2 DEFAULT NULL, p_ref IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
BEGIN
IF p_amt <= 0 THEN raise_application_error(-20303, 'Deposit amount must be positive'); END IF;
RETURN f_create_txn(p_acct_id, 'DEP', p_amt, NVL(p_descr, 'Deposit'), p_ref);
END f_deposit;

FUNCTION f_withdraw(p_acct_id IN NUMBER, p_amt IN NUMBER, p_descr IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
BEGIN
IF p_amt <= 0 THEN raise_application_error(-20304, 'Withdrawal amount must be positive'); END IF;
RETURN f_create_txn(p_acct_id, 'WD', -p_amt, NVL(p_descr, 'Withdrawal'));
END f_withdraw;

FUNCTION f_transfer(p_from_acct IN NUMBER, p_to_acct IN NUMBER, p_amt IN NUMBER, p_descr IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
v_from_txn NUMBER;
v_to_txn NUMBER;
v_ref VARCHAR2(30);
BEGIN
IF p_amt <= 0 THEN raise_application_error(-20305, 'Transfer amount must be positive'); END IF;
IF p_from_acct = p_to_acct THEN raise_application_error(-20306, 'Cannot transfer to same account'); END IF;
v_ref := 'XFER' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS');
v_from_txn := f_create_txn(p_from_acct, 'XFER_OUT', -p_amt, NVL(p_descr, 'Transfer out'), v_ref);
v_to_txn := f_create_txn(p_to_acct, 'XFER_IN', p_amt, NVL(p_descr, 'Transfer in'), v_ref);
pkg_util.p_log_aud('BNK_TXN', v_from_txn, 'TRANSFER', 'From ' || p_from_acct || ' to ' || p_to_acct || ' amt=' || p_amt);
RETURN v_from_txn;
END f_transfer;

FUNCTION f_chk_dep(p_acct_id IN NUMBER, p_amt IN NUMBER, p_chk_no IN VARCHAR2, p_drawn_on IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
v_id NUMBER;
v_hold_days NUMBER;
BEGIN
IF p_amt <= 0 THEN raise_application_error(-20307, 'Check amount must be positive'); END IF;
v_id := f_create_txn(p_acct_id, 'CHK_DEP', p_amt, 'Check deposit #' || p_chk_no, p_chk_no);
IF p_amt > 5525 THEN
v_hold_days := 7;
ELSIF p_amt > 225 THEN
v_hold_days := 2;
ELSE
v_hold_days := 0;
END IF;
IF v_hold_days > 0 THEN
IF p_amt > 225 THEN
pkg_acct.p_add_hold(p_acct_id, p_amt - 225, 'CHK_HOLD', v_hold_days, 'Check hold - Reg CC');
END IF;
END IF;
RETURN v_id;
END f_chk_dep;

FUNCTION f_cash_dep(p_acct_id IN NUMBER, p_amt IN NUMBER) RETURN NUMBER IS
BEGIN
IF p_amt <= 0 THEN raise_application_error(-20308, 'Cash amount must be positive'); END IF;
RETURN f_create_txn(p_acct_id, 'CASH_DEP', p_amt, 'Cash deposit');
END f_cash_dep;

PROCEDURE p_void(p_txn_id IN NUMBER, p_reason IN VARCHAR2) IS
v_acct NUMBER;
v_amt NUMBER;
v_sts VARCHAR2(10);
v_dt DATE;
BEGIN
SELECT acct_id, txn_amt, sts_cd, txn_dt INTO v_acct, v_amt, v_sts, v_dt
FROM bnk_txn WHERE txn_id = p_txn_id;
IF v_sts != 'POSTED' THEN raise_application_error(-20309, 'Can only void posted transactions'); END IF;
IF TRUNC(v_dt) != TRUNC(SYSDATE) THEN raise_application_error(-20310, 'Can only void same-day transactions'); END IF;
UPDATE bnk_txn SET sts_cd = 'VOID', descr = descr || ' [VOID: ' || p_reason || ']' WHERE txn_id = p_txn_id;
pkg_acct.p_update_bal(v_acct, -v_amt, 'VOID');
pkg_util.p_log_aud('BNK_TXN', p_txn_id, 'VOID', 'Voided: ' || p_reason || ' amt=' || v_amt);
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20311, 'Transaction not found');
END p_void;

PROCEDURE p_reverse(p_txn_id IN NUMBER, p_reason IN VARCHAR2) IS
v_acct NUMBER;
v_amt NUMBER;
v_typ VARCHAR2(20);
v_sts VARCHAR2(10);
v_rev_id NUMBER;
BEGIN
SELECT acct_id, txn_amt, txn_typ, sts_cd INTO v_acct, v_amt, v_typ, v_sts
FROM bnk_txn WHERE txn_id = p_txn_id;
IF v_sts != 'POSTED' THEN raise_application_error(-20312, 'Can only reverse posted transactions'); END IF;
v_rev_id := f_create_txn(v_acct, 'REV_' || v_typ, -v_amt, 'Reversal of txn ' || p_txn_id || ': ' || p_reason, 'REV' || p_txn_id);
UPDATE bnk_txn SET sts_cd = 'REVERSED' WHERE txn_id = p_txn_id;
pkg_util.p_log_aud('BNK_TXN', p_txn_id, 'REVERSE', 'Reversed: ' || p_reason || ' rev_txn=' || v_rev_id);
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20313, 'Transaction not found');
END p_reverse;

FUNCTION f_get(p_txn_id IN NUMBER) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, ref_no, descr, sts_cd, br_id, usr_id
FROM bnk_txn WHERE txn_id = p_txn_id;
RETURN v_rc;
END f_get;

FUNCTION f_search(p_acct_id IN NUMBER DEFAULT NULL, p_typ IN VARCHAR2 DEFAULT NULL, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL, p_min_amt IN NUMBER DEFAULT NULL, p_max_amt IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, ref_no, descr, sts_cd
FROM bnk_txn
WHERE (p_acct_id IS NULL OR acct_id = p_acct_id)
AND (p_typ IS NULL OR txn_typ = p_typ)
AND (p_from_dt IS NULL OR txn_dt >= p_from_dt)
AND (p_to_dt IS NULL OR txn_dt <= p_to_dt)
AND (p_min_amt IS NULL OR ABS(txn_amt) >= p_min_amt)
AND (p_max_amt IS NULL OR ABS(txn_amt) <= p_max_amt)
ORDER BY txn_dt DESC;
RETURN v_rc;
END f_search;

PROCEDURE p_ctr_check(p_acct_id IN NUMBER, p_amt IN NUMBER, p_typ IN VARCHAR2) IS
v_daily NUMBER;
v_cust_id NUMBER;
BEGIN
SELECT cust_id INTO v_cust_id FROM bnk_acct WHERE acct_id = p_acct_id;
SELECT NVL(SUM(ABS(txn_amt)), 0) INTO v_daily FROM bnk_txn t JOIN bnk_acct a ON a.acct_id = t.acct_id
WHERE a.cust_id = v_cust_id AND TRUNC(t.txn_dt) = TRUNC(SYSDATE)
AND t.txn_typ IN ('CASH_DEP','CASH_WD','DEP','WD') AND t.sts_cd = 'POSTED';
IF v_daily + p_amt >= 10000 THEN
pkg_util.p_gen_alert('CTR', 'HIGH', 'CTR threshold: cust=' || v_cust_id || ' daily_total=' || (v_daily + p_amt), 'CUST', v_cust_id);
pkg_util.p_log_aud('BNK_TXN', NULL, 'CTR', 'CTR triggered: cust=' || v_cust_id || ' amt=' || p_amt || ' daily=' || (v_daily + p_amt));
END IF;
IF p_amt BETWEEN 8000 AND 9999 THEN
v_daily := f_daily_total(p_acct_id);
IF v_daily > 9000 THEN
pkg_util.p_gen_alert('STRUCTURING', 'CRITICAL', 'Possible structuring: cust=' || v_cust_id || ' amt=' || p_amt, 'CUST', v_cust_id);
END IF;
END IF;
END p_ctr_check;

FUNCTION f_daily_total(p_acct_id IN NUMBER, p_dt IN DATE DEFAULT SYSDATE) RETURN NUMBER IS
v_tot NUMBER;
BEGIN
SELECT NVL(SUM(ABS(txn_amt)), 0) INTO v_tot FROM bnk_txn
WHERE acct_id = p_acct_id AND TRUNC(txn_dt) = TRUNC(p_dt) AND sts_cd = 'POSTED';
RETURN v_tot;
END f_daily_total;

PROCEDURE p_memo_post(p_acct_id IN NUMBER, p_amt IN NUMBER, p_descr IN VARCHAR2) IS
v_id NUMBER;
BEGIN
v_id := f_create_txn(p_acct_id, 'MEMO', p_amt, p_descr, NULL, 'N');
END p_memo_post;

PROCEDURE p_post_batch(p_batch_id IN NUMBER) IS
CURSOR c_pend IS SELECT txn_id, acct_id, txn_amt, txn_typ FROM bnk_txn
WHERE batch_id = p_batch_id AND sts_cd = 'PENDING';
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_pend LOOP
BEGIN
pkg_acct.p_update_bal(r.acct_id, r.txn_amt, r.txn_typ);
UPDATE bnk_txn SET sts_cd = 'POSTED', post_dt = SYSDATE WHERE txn_id = r.txn_id;
v_cnt := v_cnt + 1;
EXCEPTION
WHEN OTHERS THEN
UPDATE bnk_txn SET sts_cd = 'FAILED', descr = descr || ' [ERR: ' || SQLERRM || ']' WHERE txn_id = r.txn_id;
END;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_TXN', NULL, 'BATCH_POST', 'Batch ' || p_batch_id || ': posted ' || v_cnt || ' transactions');
END p_post_batch;

END pkg_txn;
/

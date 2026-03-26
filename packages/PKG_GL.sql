CREATE OR REPLACE PACKAGE pkg_gl AS
PROCEDURE p_post(p_gl_acct IN VARCHAR2, p_dr IN NUMBER, p_cr IN NUMBER, p_descr IN VARCHAR2, p_ref_typ IN VARCHAR2 DEFAULT NULL, p_ref_id IN NUMBER DEFAULT NULL);
PROCEDURE p_post_pair(p_dr_acct IN VARCHAR2, p_cr_acct IN VARCHAR2, p_amt IN NUMBER, p_descr IN VARCHAR2, p_ref_typ IN VARCHAR2 DEFAULT NULL, p_ref_id IN NUMBER DEFAULT NULL);
FUNCTION f_get_bal(p_gl_acct IN VARCHAR2) RETURN NUMBER;
FUNCTION f_trial_bal RETURN SYS_REFCURSOR;
FUNCTION f_income_stmt(p_from_dt IN DATE, p_to_dt IN DATE) RETURN SYS_REFCURSOR;
FUNCTION f_bal_sheet RETURN SYS_REFCURSOR;
PROCEDURE p_close_prd(p_prd_dt IN DATE);
FUNCTION f_get_txns(p_gl_acct IN VARCHAR2, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR;
PROCEDURE p_batch_recon;
END pkg_gl;
/

CREATE OR REPLACE PACKAGE BODY pkg_gl AS

PROCEDURE p_post(p_gl_acct IN VARCHAR2, p_dr IN NUMBER, p_cr IN NUMBER, p_descr IN VARCHAR2, p_ref_typ IN VARCHAR2 DEFAULT NULL, p_ref_id IN NUMBER DEFAULT NULL) IS
v_gl_id NUMBER;
v_gl_typ VARCHAR2(20);
BEGIN
BEGIN
SELECT gl_id, gl_typ INTO v_gl_id, v_gl_typ FROM bnk_gl WHERE gl_acct = p_gl_acct AND is_active = 'Y';
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20501, 'GL account not found: ' || p_gl_acct);
END;
INSERT INTO bnk_gl_txn (gl_txn_id, gl_id, txn_dt, dr_amt, cr_amt, descr, ref_typ, ref_id, cre_dt, cre_usr)
VALUES (seq_gl_txn_id.NEXTVAL, v_gl_id, SYSDATE, NVL(p_dr, 0), NVL(p_cr, 0), SUBSTR(p_descr, 1, 200), p_ref_typ, p_ref_id, SYSDATE, pkg_util.g_usr);
IF v_gl_typ IN ('ASSET','EXPENSE') THEN
UPDATE bnk_gl SET cur_bal = cur_bal + NVL(p_dr, 0) - NVL(p_cr, 0) WHERE gl_id = v_gl_id;
ELSE
UPDATE bnk_gl SET cur_bal = cur_bal - NVL(p_dr, 0) + NVL(p_cr, 0) WHERE gl_id = v_gl_id;
END IF;
END p_post;

PROCEDURE p_post_pair(p_dr_acct IN VARCHAR2, p_cr_acct IN VARCHAR2, p_amt IN NUMBER, p_descr IN VARCHAR2, p_ref_typ IN VARCHAR2 DEFAULT NULL, p_ref_id IN NUMBER DEFAULT NULL) IS
BEGIN
IF p_amt <= 0 THEN raise_application_error(-20502, 'GL posting amount must be positive'); END IF;
p_post(p_dr_acct, p_amt, 0, p_descr, p_ref_typ, p_ref_id);
p_post(p_cr_acct, 0, p_amt, p_descr, p_ref_typ, p_ref_id);
END p_post_pair;

FUNCTION f_get_bal(p_gl_acct IN VARCHAR2) RETURN NUMBER IS
v_bal NUMBER;
BEGIN
SELECT cur_bal INTO v_bal FROM bnk_gl WHERE gl_acct = p_gl_acct;
RETURN v_bal;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 0;
END f_get_bal;

FUNCTION f_trial_bal RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT gl_acct, gl_nm, gl_typ, gl_cat, cur_bal,
CASE WHEN gl_typ IN ('ASSET','EXPENSE') AND cur_bal >= 0 THEN cur_bal
WHEN gl_typ NOT IN ('ASSET','EXPENSE') AND cur_bal < 0 THEN ABS(cur_bal)
ELSE 0 END AS dr_bal,
CASE WHEN gl_typ NOT IN ('ASSET','EXPENSE') AND cur_bal >= 0 THEN cur_bal
WHEN gl_typ IN ('ASSET','EXPENSE') AND cur_bal < 0 THEN ABS(cur_bal)
ELSE 0 END AS cr_bal
FROM bnk_gl WHERE is_active = 'Y' ORDER BY gl_acct;
RETURN v_rc;
END f_trial_bal;

FUNCTION f_income_stmt(p_from_dt IN DATE, p_to_dt IN DATE) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT g.gl_acct, g.gl_nm, g.gl_typ,
NVL(SUM(t.cr_amt), 0) - NVL(SUM(t.dr_amt), 0) AS net_amt
FROM bnk_gl g LEFT JOIN bnk_gl_txn t ON t.gl_id = g.gl_id AND t.txn_dt BETWEEN p_from_dt AND p_to_dt
WHERE g.gl_typ IN ('REVENUE','EXPENSE') AND g.is_active = 'Y'
GROUP BY g.gl_acct, g.gl_nm, g.gl_typ ORDER BY g.gl_typ, g.gl_acct;
RETURN v_rc;
END f_income_stmt;

FUNCTION f_bal_sheet RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT gl_acct, gl_nm, gl_typ, gl_cat, cur_bal
FROM bnk_gl WHERE gl_typ IN ('ASSET','LIABILITY','EQUITY') AND is_active = 'Y'
ORDER BY DECODE(gl_typ, 'ASSET', 1, 'LIABILITY', 2, 'EQUITY', 3), gl_acct;
RETURN v_rc;
END f_bal_sheet;

PROCEDURE p_close_prd(p_prd_dt IN DATE) IS
v_rev NUMBER := 0;
v_exp NUMBER := 0;
v_net NUMBER;
BEGIN
SELECT NVL(SUM(CASE WHEN gl_typ = 'REVENUE' THEN cur_bal ELSE 0 END), 0),
NVL(SUM(CASE WHEN gl_typ = 'EXPENSE' THEN cur_bal ELSE 0 END), 0)
INTO v_rev, v_exp FROM bnk_gl WHERE gl_typ IN ('REVENUE','EXPENSE') AND is_active = 'Y';
v_net := v_rev - v_exp;
IF v_net != 0 THEN
p_post('3100', 0, GREATEST(v_net, 0), 'Period close: net income');
IF v_net < 0 THEN
p_post('3100', ABS(v_net), 0, 'Period close: net loss');
END IF;
END IF;
UPDATE bnk_gl SET cur_bal = 0 WHERE gl_typ IN ('REVENUE','EXPENSE') AND is_active = 'Y';
pkg_util.p_log_aud('BNK_GL', NULL, 'PRD_CLOSE', 'Period closed: ' || TO_CHAR(p_prd_dt, 'YYYY-MM') || ' net=' || v_net);
END p_close_prd;

FUNCTION f_get_txns(p_gl_acct IN VARCHAR2, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
v_gl_id NUMBER;
BEGIN
SELECT gl_id INTO v_gl_id FROM bnk_gl WHERE gl_acct = p_gl_acct;
OPEN v_rc FOR SELECT gl_txn_id, txn_dt, dr_amt, cr_amt, descr, ref_typ, ref_id
FROM bnk_gl_txn WHERE gl_id = v_gl_id
AND (p_from_dt IS NULL OR txn_dt >= p_from_dt)
AND (p_to_dt IS NULL OR txn_dt <= p_to_dt)
ORDER BY txn_dt DESC;
RETURN v_rc;
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20503, 'GL account not found');
END f_get_txns;

PROCEDURE p_batch_recon IS
v_gl_dep NUMBER;
v_act_dep NUMBER;
v_gl_ln NUMBER;
v_act_ln NUMBER;
v_diff NUMBER;
BEGIN
SELECT NVL(cur_bal, 0) INTO v_gl_dep FROM bnk_gl WHERE gl_acct = '2100';
SELECT NVL(SUM(cur_bal), 0) INTO v_act_dep FROM bnk_acct WHERE sts_cd = 'ACTIVE' AND acct_typ IN ('DDA','SAV','MMA','CD');
v_diff := v_gl_dep - v_act_dep;
IF ABS(v_diff) > 0.01 THEN
pkg_util.p_gen_alert('RECON', 'HIGH', 'Deposit GL variance: ' || v_diff, 'GL', NULL);
END IF;
BEGIN
SELECT NVL(cur_bal, 0) INTO v_gl_ln FROM bnk_gl WHERE gl_acct = '1300';
EXCEPTION WHEN NO_DATA_FOUND THEN v_gl_ln := 0;
END;
SELECT NVL(SUM(cur_bal), 0) INTO v_act_ln FROM bnk_loan WHERE sts_cd IN ('ACTIVE','DELINQUENT');
v_diff := v_gl_ln - v_act_ln;
IF ABS(v_diff) > 0.01 THEN
pkg_util.p_gen_alert('RECON', 'HIGH', 'Loan GL variance: ' || v_diff, 'GL', NULL);
END IF;
pkg_util.p_log_aud('BNK_GL', NULL, 'RECON', 'GL reconciliation completed');
EXCEPTION
WHEN NO_DATA_FOUND THEN
pkg_util.p_log_aud('BNK_GL', NULL, 'RECON', 'GL reconciliation skipped - missing GL accounts');
END p_batch_recon;

END pkg_gl;
/

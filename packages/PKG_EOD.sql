CREATE OR REPLACE PACKAGE pkg_eod AS
g_log_id NUMBER;
g_bus_dt DATE;
g_step NUMBER := 0;
PROCEDURE p_run_eod;
PROCEDURE p_step_begin(p_nm IN VARCHAR2);
PROCEDURE p_step_end(p_nm IN VARCHAR2, p_sts IN VARCHAR2 DEFAULT 'OK', p_msg IN VARCHAR2 DEFAULT NULL);
PROCEDURE p_accrue_deposit_int;
PROCEDURE p_assess_monthly_fees;
PROCEDURE p_release_expired_holds;
PROCEDURE p_process_cd_maturities;
PROCEDURE p_generate_statements;
PROCEDURE p_update_dormant;
PROCEDURE p_update_risk_ratings;
PROCEDURE p_reconcile_gl;
PROCEDURE p_archive_old_txns;
PROCEDURE p_run_compliance;
END pkg_eod;
/

CREATE OR REPLACE PACKAGE BODY pkg_eod AS

PROCEDURE p_run_eod IS
v_strt DATE := SYSDATE;
v_fail NUMBER := 0;
BEGIN
g_bus_dt := pkg_util.f_get_bus_dt;
g_log_id := seq_eod_id.NEXTVAL;
g_step := 0;
INSERT INTO bnk_eod_log (log_id, bus_dt, strt_dt, sts_cd, log_typ)
VALUES (g_log_id, g_bus_dt, v_strt, 'RUNNING', 'EOD');
COMMIT;
pkg_util.g_usr := 'EOD_BATCH';
BEGIN p_step_begin('HOLD_RELEASE'); p_release_expired_holds; p_step_end('HOLD_RELEASE');
EXCEPTION WHEN OTHERS THEN p_step_end('HOLD_RELEASE', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('LOAN_ACCRUE'); pkg_loan.p_batch_accrue; p_step_end('LOAN_ACCRUE');
EXCEPTION WHEN OTHERS THEN p_step_end('LOAN_ACCRUE', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('LOAN_DLQ'); pkg_loan.p_batch_dlq; p_step_end('LOAN_DLQ');
EXCEPTION WHEN OTHERS THEN p_step_end('LOAN_DLQ', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('LOAN_LATE_FEE'); pkg_loan.p_batch_late_fee; p_step_end('LOAN_LATE_FEE');
EXCEPTION WHEN OTHERS THEN p_step_end('LOAN_LATE_FEE', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('DEP_INT_ACCRUE'); p_accrue_deposit_int; p_step_end('DEP_INT_ACCRUE');
EXCEPTION WHEN OTHERS THEN p_step_end('DEP_INT_ACCRUE', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('CD_MATURITY'); p_process_cd_maturities; p_step_end('CD_MATURITY');
EXCEPTION WHEN OTHERS THEN p_step_end('CD_MATURITY', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('MONTHLY_FEES'); p_assess_monthly_fees; p_step_end('MONTHLY_FEES');
EXCEPTION WHEN OTHERS THEN p_step_end('MONTHLY_FEES', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('DORMANT_CHK'); p_update_dormant; p_step_end('DORMANT_CHK');
EXCEPTION WHEN OTHERS THEN p_step_end('DORMANT_CHK', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('RISK_UPDATE'); p_update_risk_ratings; p_step_end('RISK_UPDATE');
EXCEPTION WHEN OTHERS THEN p_step_end('RISK_UPDATE', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('GL_RECON'); p_reconcile_gl; p_step_end('GL_RECON');
EXCEPTION WHEN OTHERS THEN p_step_end('GL_RECON', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
IF TO_CHAR(SYSDATE, 'DD') = '01' THEN
BEGIN p_step_begin('STATEMENTS'); p_generate_statements; p_step_end('STATEMENTS');
EXCEPTION WHEN OTHERS THEN p_step_end('STATEMENTS', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
END IF;
BEGIN p_step_begin('COMPLIANCE'); p_run_compliance; p_step_end('COMPLIANCE');
EXCEPTION WHEN OTHERS THEN p_step_end('COMPLIANCE', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
BEGIN p_step_begin('ARCHIVE'); p_archive_old_txns; p_step_end('ARCHIVE');
EXCEPTION WHEN OTHERS THEN p_step_end('ARCHIVE', 'FAIL', SQLERRM); v_fail := v_fail + 1; END;
UPDATE bnk_eod_log SET end_dt = SYSDATE,
sts_cd = CASE WHEN v_fail = 0 THEN 'COMPLETED' ELSE 'PARTIAL' END,
tot_jobs = g_step, fail_jobs = v_fail
WHERE log_id = g_log_id;
COMMIT;
IF v_fail > 0 THEN
pkg_util.p_gen_alert('EOD_FAIL', 'CRITICAL', 'EOD completed with ' || v_fail || ' failures', 'EOD', g_log_id);
END IF;
pkg_util.p_log_aud('BNK_EOD_LOG', g_log_id, 'COMPLETE', 'EOD completed: steps=' || g_step || ' fails=' || v_fail || ' dur=' || ROUND((SYSDATE - v_strt) * 86400) || 's');
END p_run_eod;

PROCEDURE p_step_begin(p_nm IN VARCHAR2) IS
BEGIN
g_step := g_step + 1;
pkg_util.p_log_aud('BNK_EOD_LOG', g_log_id, 'STEP_START', 'Step ' || g_step || ': ' || p_nm);
END p_step_begin;

PROCEDURE p_step_end(p_nm IN VARCHAR2, p_sts IN VARCHAR2 DEFAULT 'OK', p_msg IN VARCHAR2 DEFAULT NULL) IS
BEGIN
pkg_util.p_log_aud('BNK_EOD_LOG', g_log_id, 'STEP_END', 'Step ' || g_step || ': ' || p_nm || ' [' || p_sts || '] ' || NVL(p_msg, ''));
END p_step_end;

PROCEDURE p_accrue_deposit_int IS
CURSOR c_accts IS
SELECT acct_id, cur_bal, int_rt, acct_typ FROM bnk_acct
WHERE sts_cd = 'ACTIVE' AND int_rt > 0 AND acct_typ IN ('SAV','MMA','CD');
v_daily NUMBER;
v_int NUMBER;
v_cnt NUMBER := 0;
v_is_eom VARCHAR2(1);
BEGIN
v_is_eom := CASE WHEN TRUNC(SYSDATE) = LAST_DAY(TRUNC(SYSDATE)) THEN 'Y' ELSE 'N' END;
FOR r IN c_accts LOOP
v_daily := r.int_rt / 100 / 365;
v_int := ROUND(r.cur_bal * v_daily, 2);
IF v_int > 0 THEN
UPDATE bnk_acct SET int_accrued = int_accrued + v_int, upd_dt = SYSDATE WHERE acct_id = r.acct_id;
IF v_is_eom = 'Y' THEN
UPDATE bnk_acct SET cur_bal = cur_bal + int_accrued, avl_bal = avl_bal + int_accrued,
ytd_int = ytd_int + int_accrued, int_accrued = 0, upd_dt = SYSDATE WHERE acct_id = r.acct_id;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, r.acct_id, 'INT', r.cur_bal * v_daily * 30, SYSDATE, SYSDATE, SYSDATE, 'Monthly interest credit', 'POSTED');
END IF;
v_cnt := v_cnt + 1;
END IF;
IF MOD(v_cnt, 500) = 0 THEN COMMIT; END IF;
END LOOP;
COMMIT;
END p_accrue_deposit_int;

PROCEDURE p_assess_monthly_fees IS
CURSOR c_accts IS
SELECT a.acct_id, a.cur_bal, p.mnth_fee, p.min_bal, a.acct_typ
FROM bnk_acct a JOIN bnk_prod p ON p.prod_id = a.prod_id
WHERE a.sts_cd = 'ACTIVE' AND p.mnth_fee > 0
AND (a.last_stmt_dt IS NULL OR a.last_stmt_dt < ADD_MONTHS(SYSDATE, -1));
v_waive VARCHAR2(1);
v_cnt NUMBER := 0;
BEGIN
IF TO_CHAR(SYSDATE, 'DD') != '01' THEN RETURN; END IF;
FOR r IN c_accts LOOP
v_waive := 'N';
IF r.cur_bal >= r.min_bal * 5 THEN v_waive := 'Y'; END IF;
IF pkg_acct.f_avg_bal(r.acct_id, 30) >= r.min_bal THEN v_waive := 'Y'; END IF;
IF v_waive = 'N' THEN
INSERT INTO bnk_fee_txn (fee_id, acct_id, fee_typ, fee_amt, fee_dt) VALUES (seq_fee_id.NEXTVAL, r.acct_id, 'MNTH_MAINT', r.mnth_fee, SYSDATE);
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, r.acct_id, 'FEE', -r.mnth_fee, SYSDATE, SYSDATE, SYSDATE, 'Monthly maintenance fee', 'POSTED');
UPDATE bnk_acct SET cur_bal = cur_bal - r.mnth_fee, avl_bal = avl_bal - r.mnth_fee, upd_dt = SYSDATE WHERE acct_id = r.acct_id;
ELSE
INSERT INTO bnk_fee_txn (fee_id, acct_id, fee_typ, fee_amt, fee_dt, waived) VALUES (seq_fee_id.NEXTVAL, r.acct_id, 'MNTH_MAINT', r.mnth_fee, SYSDATE, 'Y');
END IF;
v_cnt := v_cnt + 1;
END LOOP;
COMMIT;
END p_assess_monthly_fees;

PROCEDURE p_release_expired_holds IS
CURSOR c_exp IS SELECT hold_id, acct_id FROM bnk_acct_hold WHERE sts_cd = 'ACTIVE' AND exp_dt <= SYSDATE;
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_exp LOOP
pkg_acct.p_rel_hold(r.hold_id);
v_cnt := v_cnt + 1;
END LOOP;
COMMIT;
END p_release_expired_holds;

PROCEDURE p_process_cd_maturities IS
CURSOR c_mat IS
SELECT cd.cd_id, cd.acct_id, cd.prin_amt, cd.int_rt, cd.term_mths, cd.renew_typ, a.int_accrued
FROM bnk_cd cd JOIN bnk_acct a ON a.acct_id = cd.acct_id
WHERE cd.sts_cd = 'ACTIVE' AND cd.mat_dt <= SYSDATE;
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_mat LOOP
IF r.renew_typ = 'AUTO' THEN
UPDATE bnk_cd SET mat_dt = ADD_MONTHS(mat_dt, r.term_mths) WHERE cd_id = r.cd_id;
UPDATE bnk_acct SET cur_bal = cur_bal + r.int_accrued, int_accrued = 0, upd_dt = SYSDATE WHERE acct_id = r.acct_id;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, r.acct_id, 'INT', r.int_accrued, SYSDATE, SYSDATE, SYSDATE, 'CD maturity interest', 'POSTED');
pkg_util.p_gen_alert('CD_RENEW', 'INFO', 'CD ' || r.cd_id || ' auto-renewed', 'CD', r.cd_id);
ELSE
UPDATE bnk_cd SET sts_cd = 'MATURED' WHERE cd_id = r.cd_id;
UPDATE bnk_acct SET cur_bal = cur_bal + r.int_accrued, int_accrued = 0, upd_dt = SYSDATE WHERE acct_id = r.acct_id;
pkg_util.p_gen_alert('CD_MATURED', 'MEDIUM', 'CD ' || r.cd_id || ' matured, pending action', 'CD', r.cd_id);
END IF;
v_cnt := v_cnt + 1;
END LOOP;
COMMIT;
END p_process_cd_maturities;

PROCEDURE p_generate_statements IS
CURSOR c_accts IS SELECT acct_id, acct_no, cust_id, cur_bal, acct_typ FROM bnk_acct WHERE sts_cd = 'ACTIVE';
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_accts LOOP
UPDATE bnk_acct SET last_stmt_dt = SYSDATE WHERE acct_id = r.acct_id;
v_cnt := v_cnt + 1;
IF MOD(v_cnt, 500) = 0 THEN COMMIT; END IF;
END LOOP;
COMMIT;
END p_generate_statements;

PROCEDURE p_update_dormant IS
BEGIN
pkg_acct.p_batch_dormant;
END p_update_dormant;

PROCEDURE p_update_risk_ratings IS
CURSOR c_cust IS SELECT cust_id FROM bnk_cust WHERE sts_cd = 'ACTIVE';
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_cust LOOP
pkg_cust.p_update_risk(r.cust_id);
v_cnt := v_cnt + 1;
IF MOD(v_cnt, 200) = 0 THEN COMMIT; END IF;
END LOOP;
COMMIT;
END p_update_risk_ratings;

PROCEDURE p_reconcile_gl IS
BEGIN
pkg_gl.p_batch_recon;
END p_reconcile_gl;

PROCEDURE p_archive_old_txns IS
v_cnt NUMBER := 0;
BEGIN
DELETE FROM bnk_txn WHERE txn_dt < ADD_MONTHS(SYSDATE, -84) AND sts_cd IN ('POSTED','VOID','REVERSED');
v_cnt := SQL%ROWCOUNT;
IF v_cnt > 0 THEN
COMMIT;
pkg_util.p_log_aud('BNK_TXN', NULL, 'ARCHIVE', 'Archived ' || v_cnt || ' old transactions');
END IF;
END p_archive_old_txns;

PROCEDURE p_run_compliance IS
CURSOR c_high IS SELECT cust_id FROM bnk_cust WHERE risk_rtg = 'HIGH' AND sts_cd = 'ACTIVE';
v_score NUMBER;
BEGIN
FOR r IN c_high LOOP
v_score := pkg_cust.f_risk_score(r.cust_id);
IF v_score >= 80 THEN
pkg_util.p_gen_alert('COMPLIANCE', 'HIGH', 'High risk customer requires review: ' || r.cust_id, 'CUST', r.cust_id);
END IF;
END LOOP;
COMMIT;
END p_run_compliance;

END pkg_eod;
/

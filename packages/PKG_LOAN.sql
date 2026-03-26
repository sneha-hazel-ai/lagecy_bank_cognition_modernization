CREATE OR REPLACE PACKAGE pkg_loan AS
TYPE t_loan_rec IS RECORD (
loan_id NUMBER, loan_no VARCHAR2(20), cust_id NUMBER, acct_id NUMBER,
loan_typ VARCHAR2(20), orig_amt NUMBER, cur_bal NUMBER, int_rt NUMBER,
term_mths NUMBER, pmt_amt NUMBER, orig_dt DATE, mat_dt DATE,
next_pmt_dt DATE, last_pmt_dt DATE, dlq_days NUMBER, dlq_amt NUMBER,
sts_cd VARCHAR2(10), int_accrued NUMBER, ytd_int NUMBER
);
FUNCTION f_originate(
p_cust_id IN NUMBER, p_typ IN VARCHAR2, p_amt IN NUMBER, p_rt IN NUMBER,
p_term IN NUMBER, p_coll_desc IN VARCHAR2 DEFAULT NULL, p_coll_val IN NUMBER DEFAULT NULL,
p_br IN NUMBER DEFAULT NULL
) RETURN NUMBER;
PROCEDURE p_fund(p_loan_id IN NUMBER);
FUNCTION f_calc_pmt(p_amt IN NUMBER, p_rt IN NUMBER, p_term IN NUMBER) RETURN NUMBER;
PROCEDURE p_gen_amort(p_loan_id IN NUMBER);
PROCEDURE p_apply_pmt(p_loan_id IN NUMBER, p_amt IN NUMBER, p_extra_prin IN NUMBER DEFAULT 0);
FUNCTION f_payoff_amt(p_loan_id IN NUMBER, p_dt IN DATE DEFAULT SYSDATE) RETURN NUMBER;
PROCEDURE p_payoff(p_loan_id IN NUMBER);
PROCEDURE p_accrue_int(p_loan_id IN NUMBER);
PROCEDURE p_batch_accrue;
PROCEDURE p_dlq_update(p_loan_id IN NUMBER);
PROCEDURE p_batch_dlq;
PROCEDURE p_late_fee(p_loan_id IN NUMBER);
PROCEDURE p_batch_late_fee;
PROCEDURE p_charge_off(p_loan_id IN NUMBER);
FUNCTION f_get(p_loan_id IN NUMBER) RETURN t_loan_rec;
FUNCTION f_get_pmts(p_loan_id IN NUMBER) RETURN SYS_REFCURSOR;
FUNCTION f_search(p_cust_id IN NUMBER DEFAULT NULL, p_typ IN VARCHAR2 DEFAULT NULL, p_sts IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR;
FUNCTION f_dti(p_cust_id IN NUMBER, p_income IN NUMBER) RETURN NUMBER;
END pkg_loan;
/

CREATE OR REPLACE PACKAGE BODY pkg_loan AS

FUNCTION f_originate(
p_cust_id IN NUMBER, p_typ IN VARCHAR2, p_amt IN NUMBER, p_rt IN NUMBER,
p_term IN NUMBER, p_coll_desc IN VARCHAR2 DEFAULT NULL, p_coll_val IN NUMBER DEFAULT NULL,
p_br IN NUMBER DEFAULT NULL
) RETURN NUMBER IS
v_id NUMBER;
v_no VARCHAR2(20);
v_pmt NUMBER;
v_mat_dt DATE;
v_cust pkg_cust.t_cust_rec;
BEGIN
v_cust := pkg_cust.f_get(p_cust_id);
IF v_cust.sts_cd != 'ACTIVE' THEN
raise_application_error(-20401, 'Customer not active');
END IF;
IF p_typ NOT IN ('PERS','AUTO','MORT','HELOC','LOC','COMM') THEN
raise_application_error(-20402, 'Invalid loan type: ' || p_typ);
END IF;
IF p_amt <= 0 THEN raise_application_error(-20403, 'Loan amount must be positive'); END IF;
IF p_rt <= 0 OR p_rt > 30 THEN raise_application_error(-20404, 'Invalid interest rate'); END IF;
IF p_term <= 0 THEN raise_application_error(-20405, 'Invalid term'); END IF;
IF p_typ = 'MORT' AND p_coll_val IS NOT NULL AND p_amt > p_coll_val * 0.97 THEN
raise_application_error(-20406, 'LTV exceeds 97%');
END IF;
v_pmt := f_calc_pmt(p_amt, p_rt, p_term);
v_mat_dt := ADD_MONTHS(SYSDATE, p_term);
v_id := seq_loan_id.NEXTVAL;
v_no := pkg_util.f_gen_acct_no('LOAN');
INSERT INTO bnk_loan (loan_id, loan_no, cust_id, loan_typ, orig_amt, cur_bal, int_rt, term_mths,
pmt_amt, pmt_freq, orig_dt, mat_dt, next_pmt_dt, dlq_days, dlq_amt, sts_cd,
coll_desc, coll_val, int_accrued, ytd_int, br_id, cre_dt, cre_usr)
VALUES (v_id, v_no, p_cust_id, p_typ, p_amt, p_amt, p_rt, p_term,
v_pmt, 'MONTHLY', SYSDATE, v_mat_dt, ADD_MONTHS(SYSDATE, 1), 0, 0, 'PENDING',
p_coll_desc, p_coll_val, 0, 0, NVL(p_br, pkg_util.g_br), SYSDATE, pkg_util.g_usr);
pkg_util.p_log_aud('BNK_LOAN', v_id, 'ORIGINATE', 'Loan originated: ' || v_no || ' amt=' || p_amt || ' rt=' || p_rt || ' term=' || p_term);
RETURN v_id;
END f_originate;

PROCEDURE p_fund(p_loan_id IN NUMBER) IS
v_rec t_loan_rec;
v_acct_id NUMBER;
BEGIN
v_rec := f_get(p_loan_id);
IF v_rec.sts_cd != 'PENDING' THEN
raise_application_error(-20407, 'Loan not in pending status');
END IF;
v_acct_id := pkg_acct.f_open(v_rec.cust_id,
(SELECT prod_id FROM bnk_prod WHERE prod_cd = 'LOAN_DDA' AND ROWNUM = 1),
'DDA', v_rec.orig_amt);
UPDATE bnk_loan SET sts_cd = 'ACTIVE', acct_id = v_acct_id, upd_dt = SYSDATE, upd_usr = pkg_util.g_usr
WHERE loan_id = p_loan_id;
p_gen_amort(p_loan_id);
pkg_util.p_log_aud('BNK_LOAN', p_loan_id, 'FUND', 'Loan funded, disbursed to acct ' || v_acct_id);
END p_fund;

FUNCTION f_calc_pmt(p_amt IN NUMBER, p_rt IN NUMBER, p_term IN NUMBER) RETURN NUMBER IS
v_mrt NUMBER;
v_pmt NUMBER;
BEGIN
IF p_rt = 0 THEN RETURN ROUND(p_amt / p_term, 2); END IF;
v_mrt := p_rt / 100 / 12;
v_pmt := p_amt * (v_mrt * POWER(1 + v_mrt, p_term)) / (POWER(1 + v_mrt, p_term) - 1);
RETURN ROUND(v_pmt, 2);
END f_calc_pmt;

PROCEDURE p_gen_amort(p_loan_id IN NUMBER) IS
v_rec t_loan_rec;
v_bal NUMBER;
v_mrt NUMBER;
v_int NUMBER;
v_prin NUMBER;
v_pmt_dt DATE;
BEGIN
v_rec := f_get(p_loan_id);
v_bal := v_rec.orig_amt;
v_mrt := v_rec.int_rt / 100 / 12;
v_pmt_dt := v_rec.next_pmt_dt;
FOR i IN 1..v_rec.term_mths LOOP
v_int := ROUND(v_bal * v_mrt, 2);
IF i = v_rec.term_mths THEN
v_prin := v_bal;
ELSE
v_prin := ROUND(v_rec.pmt_amt - v_int, 2);
END IF;
v_bal := v_bal - v_prin;
IF v_bal < 0 THEN v_bal := 0; END IF;
v_pmt_dt := ADD_MONTHS(v_rec.next_pmt_dt, i - 1);
END LOOP;
END p_gen_amort;

PROCEDURE p_apply_pmt(p_loan_id IN NUMBER, p_amt IN NUMBER, p_extra_prin IN NUMBER DEFAULT 0) IS
v_rec t_loan_rec;
v_int NUMBER;
v_prin NUMBER;
v_fee NUMBER := 0;
v_late NUMBER := 0;
v_total NUMBER;
v_pmt_id NUMBER;
BEGIN
v_rec := f_get(p_loan_id);
IF v_rec.sts_cd NOT IN ('ACTIVE','DELINQUENT') THEN
raise_application_error(-20408, 'Loan not active');
END IF;
IF p_amt <= 0 THEN raise_application_error(-20409, 'Payment must be positive'); END IF;
v_total := p_amt;
IF v_rec.dlq_days > 15 THEN
v_late := LEAST(v_total * 0.05, 50);
v_total := v_total - v_late;
END IF;
v_int := LEAST(v_rec.int_accrued, v_total);
v_total := v_total - v_int;
v_prin := v_total + p_extra_prin;
IF v_prin > v_rec.cur_bal THEN v_prin := v_rec.cur_bal; END IF;
v_pmt_id := seq_pmt_id.NEXTVAL;
INSERT INTO bnk_ln_pmt (pmt_id, loan_id, pmt_dt, pmt_amt, prin_amt, int_amt, fee_amt, late_fee, sts_cd, cre_dt, cre_usr)
VALUES (v_pmt_id, p_loan_id, SYSDATE, p_amt + p_extra_prin, v_prin, v_int, v_fee, v_late, 'POSTED', SYSDATE, pkg_util.g_usr);
UPDATE bnk_loan SET cur_bal = cur_bal - v_prin, int_accrued = GREATEST(int_accrued - v_int, 0),
ytd_int = ytd_int + v_int, last_pmt_dt = SYSDATE, last_pmt_amt = p_amt + p_extra_prin,
next_pmt_dt = ADD_MONTHS(next_pmt_dt, 1),
dlq_days = 0, dlq_amt = 0,
sts_cd = CASE WHEN cur_bal - v_prin <= 0 THEN 'PAID_OFF' ELSE sts_cd END,
upd_dt = SYSDATE, upd_usr = pkg_util.g_usr
WHERE loan_id = p_loan_id;
pkg_util.p_log_aud('BNK_LOAN', p_loan_id, 'PAYMENT', 'Payment applied: total=' || (p_amt + p_extra_prin) || ' prin=' || v_prin || ' int=' || v_int);
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE BETWEEN -20400 AND -20409 THEN RAISE; END IF;
raise_application_error(-20410, 'Payment failed: ' || SQLERRM);
END p_apply_pmt;

FUNCTION f_payoff_amt(p_loan_id IN NUMBER, p_dt IN DATE DEFAULT SYSDATE) RETURN NUMBER IS
v_rec t_loan_rec;
v_days NUMBER;
v_per_diem NUMBER;
v_payoff NUMBER;
BEGIN
v_rec := f_get(p_loan_id);
v_days := GREATEST(p_dt - NVL(v_rec.last_pmt_dt, v_rec.orig_dt), 0);
v_per_diem := v_rec.cur_bal * (v_rec.int_rt / 100) / 365;
v_payoff := v_rec.cur_bal + v_rec.int_accrued + (v_per_diem * v_days);
RETURN ROUND(v_payoff, 2);
END f_payoff_amt;

PROCEDURE p_payoff(p_loan_id IN NUMBER) IS
v_amt NUMBER;
BEGIN
v_amt := f_payoff_amt(p_loan_id);
p_apply_pmt(p_loan_id, v_amt);
UPDATE bnk_loan SET sts_cd = 'PAID_OFF', cur_bal = 0, upd_dt = SYSDATE WHERE loan_id = p_loan_id;
pkg_util.p_log_aud('BNK_LOAN', p_loan_id, 'PAYOFF', 'Loan paid off: ' || v_amt);
END p_payoff;

PROCEDURE p_accrue_int(p_loan_id IN NUMBER) IS
v_rec t_loan_rec;
v_daily_rt NUMBER;
v_int NUMBER;
BEGIN
v_rec := f_get(p_loan_id);
IF v_rec.sts_cd != 'ACTIVE' AND v_rec.sts_cd != 'DELINQUENT' THEN RETURN; END IF;
v_daily_rt := v_rec.int_rt / 100 / 365;
v_int := ROUND(v_rec.cur_bal * v_daily_rt, 2);
UPDATE bnk_loan SET int_accrued = int_accrued + v_int, upd_dt = SYSDATE WHERE loan_id = p_loan_id;
END p_accrue_int;

PROCEDURE p_batch_accrue IS
CURSOR c_loans IS SELECT loan_id FROM bnk_loan WHERE sts_cd IN ('ACTIVE','DELINQUENT');
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_loans LOOP
p_accrue_int(r.loan_id);
v_cnt := v_cnt + 1;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_LOAN', NULL, 'BATCH_ACCRUE', 'Accrued interest on ' || v_cnt || ' loans');
END p_batch_accrue;

PROCEDURE p_dlq_update(p_loan_id IN NUMBER) IS
v_rec t_loan_rec;
v_days NUMBER;
BEGIN
v_rec := f_get(p_loan_id);
IF v_rec.sts_cd NOT IN ('ACTIVE','DELINQUENT') THEN RETURN; END IF;
IF v_rec.next_pmt_dt < SYSDATE THEN
v_days := TRUNC(SYSDATE) - TRUNC(v_rec.next_pmt_dt);
UPDATE bnk_loan SET dlq_days = v_days, dlq_amt = v_rec.pmt_amt * CEIL(v_days / 30),
sts_cd = CASE WHEN v_days > 0 THEN 'DELINQUENT' ELSE sts_cd END,
upd_dt = SYSDATE WHERE loan_id = p_loan_id;
IF v_days >= 90 THEN
pkg_util.p_gen_alert('LOAN_DLQ_90', 'CRITICAL', 'Loan ' || v_rec.loan_no || ' 90+ days past due', 'LOAN', p_loan_id);
ELSIF v_days >= 60 THEN
pkg_util.p_gen_alert('LOAN_DLQ_60', 'HIGH', 'Loan ' || v_rec.loan_no || ' 60+ days past due', 'LOAN', p_loan_id);
ELSIF v_days >= 30 THEN
pkg_util.p_gen_alert('LOAN_DLQ_30', 'MEDIUM', 'Loan ' || v_rec.loan_no || ' 30+ days past due', 'LOAN', p_loan_id);
END IF;
ELSE
IF v_rec.sts_cd = 'DELINQUENT' THEN
UPDATE bnk_loan SET sts_cd = 'ACTIVE', dlq_days = 0, dlq_amt = 0, upd_dt = SYSDATE WHERE loan_id = p_loan_id;
END IF;
END IF;
END p_dlq_update;

PROCEDURE p_batch_dlq IS
CURSOR c_loans IS SELECT loan_id FROM bnk_loan WHERE sts_cd IN ('ACTIVE','DELINQUENT');
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_loans LOOP
p_dlq_update(r.loan_id);
v_cnt := v_cnt + 1;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_LOAN', NULL, 'BATCH_DLQ', 'Delinquency updated on ' || v_cnt || ' loans');
END p_batch_dlq;

PROCEDURE p_late_fee(p_loan_id IN NUMBER) IS
v_rec t_loan_rec;
v_fee NUMBER;
BEGIN
v_rec := f_get(p_loan_id);
IF v_rec.dlq_days >= 15 THEN
v_fee := LEAST(ROUND(v_rec.pmt_amt * 0.05, 2), 50);
INSERT INTO bnk_ln_pmt (pmt_id, loan_id, pmt_dt, pmt_amt, prin_amt, int_amt, fee_amt, late_fee, sts_cd, cre_dt)
VALUES (seq_pmt_id.NEXTVAL, p_loan_id, SYSDATE, 0, 0, 0, 0, v_fee, 'POSTED', SYSDATE);
UPDATE bnk_loan SET cur_bal = cur_bal + v_fee, upd_dt = SYSDATE WHERE loan_id = p_loan_id;
pkg_util.p_log_aud('BNK_LOAN', p_loan_id, 'LATE_FEE', 'Late fee assessed: ' || v_fee);
END IF;
END p_late_fee;

PROCEDURE p_batch_late_fee IS
CURSOR c_dlq IS SELECT loan_id FROM bnk_loan WHERE sts_cd = 'DELINQUENT' AND dlq_days >= 15;
BEGIN
FOR r IN c_dlq LOOP
p_late_fee(r.loan_id);
END LOOP;
COMMIT;
END p_batch_late_fee;

PROCEDURE p_charge_off(p_loan_id IN NUMBER) IS
v_rec t_loan_rec;
BEGIN
v_rec := f_get(p_loan_id);
IF v_rec.dlq_days < 120 THEN
raise_application_error(-20411, 'Cannot charge off before 120 days delinquent');
END IF;
UPDATE bnk_loan SET sts_cd = 'CHARGED_OFF', upd_dt = SYSDATE, upd_usr = pkg_util.g_usr WHERE loan_id = p_loan_id;
pkg_util.p_gen_alert('CHARGE_OFF', 'CRITICAL', 'Loan ' || v_rec.loan_no || ' charged off: bal=' || v_rec.cur_bal, 'LOAN', p_loan_id);
pkg_util.p_log_aud('BNK_LOAN', p_loan_id, 'CHARGE_OFF', 'Charged off: bal=' || v_rec.cur_bal);
END p_charge_off;

FUNCTION f_get(p_loan_id IN NUMBER) RETURN t_loan_rec IS
v_rec t_loan_rec;
BEGIN
SELECT loan_id, loan_no, cust_id, acct_id, loan_typ, orig_amt, cur_bal, int_rt,
term_mths, pmt_amt, orig_dt, mat_dt, next_pmt_dt, last_pmt_dt,
dlq_days, dlq_amt, sts_cd, int_accrued, ytd_int
INTO v_rec.loan_id, v_rec.loan_no, v_rec.cust_id, v_rec.acct_id, v_rec.loan_typ,
v_rec.orig_amt, v_rec.cur_bal, v_rec.int_rt, v_rec.term_mths, v_rec.pmt_amt,
v_rec.orig_dt, v_rec.mat_dt, v_rec.next_pmt_dt, v_rec.last_pmt_dt,
v_rec.dlq_days, v_rec.dlq_amt, v_rec.sts_cd, v_rec.int_accrued, v_rec.ytd_int
FROM bnk_loan WHERE loan_id = p_loan_id;
RETURN v_rec;
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20412, 'Loan not found: ' || p_loan_id);
END f_get;

FUNCTION f_get_pmts(p_loan_id IN NUMBER) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT pmt_id, pmt_dt, pmt_amt, prin_amt, int_amt, fee_amt, late_fee, sts_cd
FROM bnk_ln_pmt WHERE loan_id = p_loan_id ORDER BY pmt_dt DESC;
RETURN v_rc;
END f_get_pmts;

FUNCTION f_search(p_cust_id IN NUMBER DEFAULT NULL, p_typ IN VARCHAR2 DEFAULT NULL, p_sts IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT loan_id, loan_no, cust_id, loan_typ, orig_amt, cur_bal, int_rt, pmt_amt, sts_cd, mat_dt
FROM bnk_loan
WHERE (p_cust_id IS NULL OR cust_id = p_cust_id)
AND (p_typ IS NULL OR loan_typ = p_typ)
AND (p_sts IS NULL OR sts_cd = p_sts)
ORDER BY orig_dt DESC;
RETURN v_rc;
END f_search;

FUNCTION f_dti(p_cust_id IN NUMBER, p_income IN NUMBER) RETURN NUMBER IS
v_total_pmt NUMBER;
BEGIN
IF p_income <= 0 THEN RETURN 999; END IF;
SELECT NVL(SUM(pmt_amt), 0) INTO v_total_pmt FROM bnk_loan WHERE cust_id = p_cust_id AND sts_cd IN ('ACTIVE','DELINQUENT');
RETURN ROUND(v_total_pmt / p_income * 100, 2);
END f_dti;

END pkg_loan;
/

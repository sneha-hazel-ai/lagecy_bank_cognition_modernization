CREATE OR REPLACE PACKAGE pkg_cd AS
TYPE t_cd_rec IS RECORD (
cd_id NUMBER, acct_id NUMBER, prin_amt NUMBER, int_rt NUMBER,
term_mths NUMBER, mat_dt DATE, renew_typ VARCHAR2(10),
penalty_rt NUMBER, sts_cd VARCHAR2(10), cre_dt DATE
);
FUNCTION f_open(
p_cust_id IN NUMBER, p_amt IN NUMBER, p_rt IN NUMBER,
p_term IN NUMBER, p_renew IN VARCHAR2 DEFAULT 'AUTO',
p_br IN NUMBER DEFAULT NULL
) RETURN NUMBER;
PROCEDURE p_early_withdraw(p_cd_id IN NUMBER);
FUNCTION f_calc_penalty(p_cd_id IN NUMBER) RETURN NUMBER;
FUNCTION f_calc_interest(p_cd_id IN NUMBER) RETURN NUMBER;
PROCEDURE p_renew(p_cd_id IN NUMBER, p_new_rt IN NUMBER DEFAULT NULL, p_new_term IN NUMBER DEFAULT NULL);
PROCEDURE p_change_renew_type(p_cd_id IN NUMBER, p_renew_typ IN VARCHAR2);
FUNCTION f_get(p_cd_id IN NUMBER) RETURN t_cd_rec;
FUNCTION f_get_by_acct(p_acct_id IN NUMBER) RETURN t_cd_rec;
FUNCTION f_search(p_cust_id IN NUMBER DEFAULT NULL, p_sts IN VARCHAR2 DEFAULT NULL, p_mat_before IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR;
PROCEDURE p_batch_maturity;
PROCEDURE p_batch_accrue;
FUNCTION f_rate_sheet RETURN SYS_REFCURSOR;
PROCEDURE p_rate_bump(p_cd_id IN NUMBER, p_new_rt IN NUMBER);
FUNCTION f_maturity_report(p_days IN NUMBER DEFAULT 30) RETURN SYS_REFCURSOR;
END pkg_cd;
/

CREATE OR REPLACE PACKAGE BODY pkg_cd AS

FUNCTION f_open(
p_cust_id IN NUMBER, p_amt IN NUMBER, p_rt IN NUMBER,
p_term IN NUMBER, p_renew IN VARCHAR2 DEFAULT 'AUTO',
p_br IN NUMBER DEFAULT NULL
) RETURN NUMBER IS
v_cd_id NUMBER;
v_acct_id NUMBER;
v_prod_id NUMBER;
v_mat_dt DATE;
v_min NUMBER;
v_penalty NUMBER;
BEGIN
IF p_amt <= 0 THEN raise_application_error(-20801, 'CD amount must be positive'); END IF;
IF p_term NOT IN (3, 6, 9, 12, 18, 24, 36, 48, 60) THEN
raise_application_error(-20802, 'Invalid CD term: ' || p_term || ' months');
END IF;
IF p_rt <= 0 OR p_rt > 15 THEN raise_application_error(-20803, 'Invalid CD rate'); END IF;
BEGIN
SELECT MIN(min_bal) INTO v_min FROM bnk_prod WHERE prod_typ = 'CD' AND is_active = 'Y';
EXCEPTION WHEN NO_DATA_FOUND THEN v_min := 500;
END;
IF p_amt < NVL(v_min, 500) THEN
raise_application_error(-20804, 'CD amount below minimum: ' || NVL(v_min, 500));
END IF;
BEGIN
SELECT prod_id INTO v_prod_id FROM bnk_prod WHERE prod_typ = 'CD' AND is_active = 'Y' AND ROWNUM = 1;
EXCEPTION WHEN NO_DATA_FOUND THEN raise_application_error(-20805, 'No CD product available');
END;
v_acct_id := pkg_acct.f_open(p_cust_id, v_prod_id, 'CD', p_amt, p_br);
v_mat_dt := ADD_MONTHS(SYSDATE, p_term);
CASE
WHEN p_term <= 6 THEN v_penalty := p_rt * 0.25;
WHEN p_term <= 12 THEN v_penalty := p_rt * 0.50;
WHEN p_term <= 36 THEN v_penalty := p_rt * 0.75;
ELSE v_penalty := p_rt;
END CASE;
v_cd_id := seq_cd_id.NEXTVAL;
INSERT INTO bnk_cd (cd_id, acct_id, prin_amt, int_rt, term_mths, mat_dt, renew_typ, penalty_rt, sts_cd, cre_dt)
VALUES (v_cd_id, v_acct_id, p_amt, p_rt, p_term, v_mat_dt, p_renew, v_penalty, 'ACTIVE', SYSDATE);
UPDATE bnk_acct SET int_rt = p_rt WHERE acct_id = v_acct_id;
pkg_util.p_log_aud('BNK_CD', v_cd_id, 'OPEN', 'CD opened: amt=' || p_amt || ' rt=' || p_rt || ' term=' || p_term || ' mat=' || TO_CHAR(v_mat_dt, 'MM/DD/YYYY'));
RETURN v_cd_id;
END f_open;

PROCEDURE p_early_withdraw(p_cd_id IN NUMBER) IS
v_rec t_cd_rec;
v_penalty NUMBER;
v_interest NUMBER;
v_net NUMBER;
BEGIN
v_rec := f_get(p_cd_id);
IF v_rec.sts_cd != 'ACTIVE' THEN raise_application_error(-20806, 'CD not active'); END IF;
v_penalty := f_calc_penalty(p_cd_id);
v_interest := f_calc_interest(p_cd_id);
v_net := v_interest - v_penalty;
IF v_net > 0 THEN
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, v_rec.acct_id, 'INT', v_net, SYSDATE, SYSDATE, SYSDATE, 'CD interest less penalty', 'POSTED');
UPDATE bnk_acct SET cur_bal = cur_bal + v_net, avl_bal = avl_bal + v_net WHERE acct_id = v_rec.acct_id;
ELSIF v_net < 0 THEN
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, v_rec.acct_id, 'PENALTY', v_net, SYSDATE, SYSDATE, SYSDATE, 'CD early withdrawal penalty', 'POSTED');
UPDATE bnk_acct SET cur_bal = cur_bal + v_net, avl_bal = avl_bal + v_net WHERE acct_id = v_rec.acct_id;
END IF;
INSERT INTO bnk_fee_txn (fee_id, acct_id, fee_typ, fee_amt, fee_dt, ref_id)
VALUES (seq_fee_id.NEXTVAL, v_rec.acct_id, 'CD_PENALTY', v_penalty, SYSDATE, p_cd_id);
UPDATE bnk_cd SET sts_cd = 'WITHDRAWN' WHERE cd_id = p_cd_id;
pkg_util.p_log_aud('BNK_CD', p_cd_id, 'EARLY_WD', 'Early withdrawal: int=' || v_interest || ' penalty=' || v_penalty || ' net=' || v_net);
pkg_util.p_gen_alert('CD_EARLY_WD', 'MEDIUM', 'CD ' || p_cd_id || ' early withdrawal, penalty=' || v_penalty, 'CD', p_cd_id);
END p_early_withdraw;

FUNCTION f_calc_penalty(p_cd_id IN NUMBER) RETURN NUMBER IS
v_rec t_cd_rec;
v_days NUMBER;
v_penalty_days NUMBER;
v_daily_int NUMBER;
BEGIN
v_rec := f_get(p_cd_id);
v_days := GREATEST(TRUNC(SYSDATE) - TRUNC(v_rec.cre_dt), 1);
v_daily_int := v_rec.prin_amt * (v_rec.int_rt / 100) / 365;
CASE
WHEN v_rec.term_mths <= 6 THEN v_penalty_days := 90;
WHEN v_rec.term_mths <= 12 THEN v_penalty_days := 180;
WHEN v_rec.term_mths <= 36 THEN v_penalty_days := 270;
ELSE v_penalty_days := 365;
END CASE;
RETURN ROUND(v_daily_int * v_penalty_days, 2);
END f_calc_penalty;

FUNCTION f_calc_interest(p_cd_id IN NUMBER) RETURN NUMBER IS
v_rec t_cd_rec;
v_days NUMBER;
v_int NUMBER;
BEGIN
v_rec := f_get(p_cd_id);
v_days := GREATEST(TRUNC(SYSDATE) - TRUNC(v_rec.cre_dt), 0);
v_int := v_rec.prin_amt * (v_rec.int_rt / 100) * v_days / 365;
RETURN ROUND(v_int, 2);
END f_calc_interest;

PROCEDURE p_renew(p_cd_id IN NUMBER, p_new_rt IN NUMBER DEFAULT NULL, p_new_term IN NUMBER DEFAULT NULL) IS
v_rec t_cd_rec;
v_int NUMBER;
v_new_prin NUMBER;
v_new_mat DATE;
v_new_rt NUMBER;
v_new_term NUMBER;
BEGIN
v_rec := f_get(p_cd_id);
IF v_rec.sts_cd NOT IN ('ACTIVE', 'MATURED') THEN raise_application_error(-20807, 'CD cannot be renewed'); END IF;
v_int := f_calc_interest(p_cd_id);
v_new_prin := v_rec.prin_amt + v_int;
v_new_rt := NVL(p_new_rt, v_rec.int_rt);
v_new_term := NVL(p_new_term, v_rec.term_mths);
v_new_mat := ADD_MONTHS(GREATEST(v_rec.mat_dt, SYSDATE), v_new_term);
UPDATE bnk_cd SET prin_amt = v_new_prin, int_rt = v_new_rt, term_mths = v_new_term,
mat_dt = v_new_mat, sts_cd = 'ACTIVE',
penalty_rt = CASE WHEN v_new_term <= 6 THEN v_new_rt * 0.25 WHEN v_new_term <= 12 THEN v_new_rt * 0.50
WHEN v_new_term <= 36 THEN v_new_rt * 0.75 ELSE v_new_rt END
WHERE cd_id = p_cd_id;
UPDATE bnk_acct SET cur_bal = v_new_prin, avl_bal = 0, int_rt = v_new_rt,
ytd_int = ytd_int + v_int, int_accrued = 0 WHERE acct_id = v_rec.acct_id;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, v_rec.acct_id, 'INT', v_int, SYSDATE, SYSDATE, SYSDATE,
'CD renewal interest - new prin=' || v_new_prin, 'POSTED');
pkg_util.p_log_aud('BNK_CD', p_cd_id, 'RENEW', 'Renewed: prin=' || v_new_prin || ' rt=' || v_new_rt || ' term=' || v_new_term || ' mat=' || TO_CHAR(v_new_mat, 'MM/DD/YYYY'));
END p_renew;

PROCEDURE p_change_renew_type(p_cd_id IN NUMBER, p_renew_typ IN VARCHAR2) IS
BEGIN
IF p_renew_typ NOT IN ('AUTO', 'MANUAL', 'CLOSE') THEN
raise_application_error(-20808, 'Invalid renewal type');
END IF;
UPDATE bnk_cd SET renew_typ = p_renew_typ WHERE cd_id = p_cd_id;
IF SQL%ROWCOUNT = 0 THEN raise_application_error(-20809, 'CD not found'); END IF;
pkg_util.p_log_aud('BNK_CD', p_cd_id, 'CHG_RENEW', 'Renewal type changed to ' || p_renew_typ);
END p_change_renew_type;

FUNCTION f_get(p_cd_id IN NUMBER) RETURN t_cd_rec IS
v_rec t_cd_rec;
BEGIN
SELECT cd_id, acct_id, prin_amt, int_rt, term_mths, mat_dt, renew_typ, penalty_rt, sts_cd, cre_dt
INTO v_rec.cd_id, v_rec.acct_id, v_rec.prin_amt, v_rec.int_rt, v_rec.term_mths,
v_rec.mat_dt, v_rec.renew_typ, v_rec.penalty_rt, v_rec.sts_cd, v_rec.cre_dt
FROM bnk_cd WHERE cd_id = p_cd_id;
RETURN v_rec;
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20810, 'CD not found: ' || p_cd_id);
END f_get;

FUNCTION f_get_by_acct(p_acct_id IN NUMBER) RETURN t_cd_rec IS
v_cd_id NUMBER;
BEGIN
SELECT cd_id INTO v_cd_id FROM bnk_cd WHERE acct_id = p_acct_id AND sts_cd = 'ACTIVE' AND ROWNUM = 1;
RETURN f_get(v_cd_id);
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20811, 'No active CD for account');
END f_get_by_acct;

FUNCTION f_search(p_cust_id IN NUMBER DEFAULT NULL, p_sts IN VARCHAR2 DEFAULT NULL, p_mat_before IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT cd.cd_id, cd.acct_id, a.acct_no, a.cust_id, cd.prin_amt, cd.int_rt, cd.term_mths,
cd.mat_dt, cd.renew_typ, cd.sts_cd, cd.cre_dt
FROM bnk_cd cd JOIN bnk_acct a ON a.acct_id = cd.acct_id
WHERE (p_cust_id IS NULL OR a.cust_id = p_cust_id)
AND (p_sts IS NULL OR cd.sts_cd = p_sts)
AND (p_mat_before IS NULL OR cd.mat_dt <= p_mat_before)
ORDER BY cd.mat_dt;
RETURN v_rc;
END f_search;

PROCEDURE p_batch_maturity IS
CURSOR c_mat IS
SELECT cd_id, acct_id, prin_amt, int_rt, term_mths, renew_typ FROM bnk_cd
WHERE sts_cd = 'ACTIVE' AND mat_dt <= SYSDATE;
v_cnt_renew NUMBER := 0;
v_cnt_mature NUMBER := 0;
v_int NUMBER;
BEGIN
FOR r IN c_mat LOOP
IF r.renew_typ = 'AUTO' THEN
p_renew(r.cd_id);
v_cnt_renew := v_cnt_renew + 1;
ELSIF r.renew_typ = 'CLOSE' THEN
v_int := f_calc_interest(r.cd_id);
UPDATE bnk_acct SET cur_bal = cur_bal + v_int, avl_bal = avl_bal + v_int,
ytd_int = ytd_int + v_int, int_accrued = 0 WHERE acct_id = r.acct_id;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, descr, sts_cd)
VALUES (seq_txn_id.NEXTVAL, r.acct_id, 'INT', v_int, SYSDATE, SYSDATE, SYSDATE, 'CD maturity interest', 'POSTED');
UPDATE bnk_cd SET sts_cd = 'MATURED' WHERE cd_id = r.cd_id;
v_cnt_mature := v_cnt_mature + 1;
ELSE
UPDATE bnk_cd SET sts_cd = 'MATURED' WHERE cd_id = r.cd_id;
pkg_util.p_gen_alert('CD_MATURED', 'MEDIUM', 'CD ' || r.cd_id || ' matured, awaiting instructions', 'CD', r.cd_id);
v_cnt_mature := v_cnt_mature + 1;
END IF;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_CD', NULL, 'BATCH_MAT', 'CD maturity batch: renewed=' || v_cnt_renew || ' matured=' || v_cnt_mature);
END p_batch_maturity;

PROCEDURE p_batch_accrue IS
CURSOR c_active IS SELECT cd_id, acct_id, prin_amt, int_rt FROM bnk_cd WHERE sts_cd = 'ACTIVE';
v_daily NUMBER;
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_active LOOP
v_daily := ROUND(r.prin_amt * (r.int_rt / 100) / 365, 2);
IF v_daily > 0 THEN
UPDATE bnk_acct SET int_accrued = int_accrued + v_daily WHERE acct_id = r.acct_id;
v_cnt := v_cnt + 1;
END IF;
END LOOP;
COMMIT;
pkg_util.p_log_aud('BNK_CD', NULL, 'BATCH_ACCRUE', 'CD accrual batch: ' || v_cnt || ' CDs');
END p_batch_accrue;

FUNCTION f_rate_sheet RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT lkp_cd AS term, lkp_val AS apy, lkp_desc AS min_deposit
FROM bnk_lkp WHERE lkp_typ = 'CD_RATE' AND is_active = 'Y'
ORDER BY TO_NUMBER(REGEXP_REPLACE(lkp_cd, '[^0-9]', ''));
RETURN v_rc;
END f_rate_sheet;

PROCEDURE p_rate_bump(p_cd_id IN NUMBER, p_new_rt IN NUMBER) IS
v_rec t_cd_rec;
BEGIN
v_rec := f_get(p_cd_id);
IF v_rec.sts_cd != 'ACTIVE' THEN raise_application_error(-20812, 'CD not active'); END IF;
IF p_new_rt <= v_rec.int_rt THEN raise_application_error(-20813, 'New rate must be higher'); END IF;
UPDATE bnk_cd SET int_rt = p_new_rt WHERE cd_id = p_cd_id;
UPDATE bnk_acct SET int_rt = p_new_rt WHERE acct_id = v_rec.acct_id;
pkg_util.p_log_aud('BNK_CD', p_cd_id, 'RATE_BUMP', 'Rate bumped from ' || v_rec.int_rt || ' to ' || p_new_rt);
END p_rate_bump;

FUNCTION f_maturity_report(p_days IN NUMBER DEFAULT 30) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT cd.cd_id, a.acct_no, a.cust_id,
(SELECT CASE WHEN c.cust_typ='IND' THEN c.last_nm||', '||c.frst_nm ELSE c.bus_nm END FROM bnk_cust c WHERE c.cust_id = a.cust_id) AS cust_nm,
cd.prin_amt, cd.int_rt, cd.term_mths, cd.mat_dt, cd.renew_typ,
ROUND(SYSDATE - cd.mat_dt) AS days_to_mat
FROM bnk_cd cd JOIN bnk_acct a ON a.acct_id = cd.acct_id
WHERE cd.sts_cd = 'ACTIVE' AND cd.mat_dt <= SYSDATE + p_days
ORDER BY cd.mat_dt;
RETURN v_rc;
END f_maturity_report;

END pkg_cd;
/

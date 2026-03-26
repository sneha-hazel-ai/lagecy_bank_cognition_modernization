CREATE OR REPLACE PACKAGE pkg_cust AS
TYPE t_cust_rec IS RECORD (
cust_id NUMBER, cust_typ VARCHAR2(10), frst_nm VARCHAR2(50), last_nm VARCHAR2(50),
mid_nm VARCHAR2(50), bus_nm VARCHAR2(200), ssn_tin VARCHAR2(11), dob DATE,
addr_1 VARCHAR2(200), addr_2 VARCHAR2(200), city VARCHAR2(100), st_cd VARCHAR2(2),
zip VARCHAR2(10), ph_hm VARCHAR2(20), ph_wk VARCHAR2(20), ph_mb VARCHAR2(20),
email VARCHAR2(150), risk_rtg VARCHAR2(10), sts_cd VARCHAR2(10), kyc_dt DATE,
cip_sts VARCHAR2(10), br_id NUMBER, cre_dt DATE
);
TYPE t_cust_tbl IS TABLE OF t_cust_rec INDEX BY BINARY_INTEGER;
FUNCTION f_create(
p_typ IN VARCHAR2, p_frst IN VARCHAR2, p_last IN VARCHAR2, p_mid IN VARCHAR2 DEFAULT NULL,
p_bus IN VARCHAR2 DEFAULT NULL, p_ssn IN VARCHAR2 DEFAULT NULL, p_dob IN DATE DEFAULT NULL,
p_addr1 IN VARCHAR2 DEFAULT NULL, p_addr2 IN VARCHAR2 DEFAULT NULL, p_city IN VARCHAR2 DEFAULT NULL,
p_st IN VARCHAR2 DEFAULT NULL, p_zip IN VARCHAR2 DEFAULT NULL, p_ph_hm IN VARCHAR2 DEFAULT NULL,
p_ph_wk IN VARCHAR2 DEFAULT NULL, p_ph_mb IN VARCHAR2 DEFAULT NULL, p_email IN VARCHAR2 DEFAULT NULL,
p_dl IN VARCHAR2 DEFAULT NULL, p_dl_st IN VARCHAR2 DEFAULT NULL, p_br IN NUMBER DEFAULT NULL
) RETURN NUMBER;
FUNCTION f_get(p_cust_id IN NUMBER) RETURN t_cust_rec;
FUNCTION f_get_by_ssn(p_ssn IN VARCHAR2) RETURN t_cust_rec;
PROCEDURE p_update(p_cust_id IN NUMBER, p_field IN VARCHAR2, p_val IN VARCHAR2);
PROCEDURE p_close(p_cust_id IN NUMBER);
FUNCTION f_search(p_last IN VARCHAR2 DEFAULT NULL, p_frst IN VARCHAR2 DEFAULT NULL, p_ssn IN VARCHAR2 DEFAULT NULL, p_ph IN VARCHAR2 DEFAULT NULL) RETURN t_cust_tbl;
PROCEDURE p_merge(p_from_id IN NUMBER, p_to_id IN NUMBER);
PROCEDURE p_kyc_update(p_cust_id IN NUMBER, p_sts IN VARCHAR2);
PROCEDURE p_cip_verify(p_cust_id IN NUMBER);
FUNCTION f_risk_score(p_cust_id IN NUMBER) RETURN NUMBER;
PROCEDURE p_update_risk(p_cust_id IN NUMBER);
FUNCTION f_get_accts(p_cust_id IN NUMBER) RETURN SYS_REFCURSOR;
FUNCTION f_get_loans(p_cust_id IN NUMBER) RETURN SYS_REFCURSOR;
FUNCTION f_total_deposits(p_cust_id IN NUMBER) RETURN NUMBER;
FUNCTION f_total_loans(p_cust_id IN NUMBER) RETURN NUMBER;
PROCEDURE p_validate(p_rec IN t_cust_rec);
END pkg_cust;
/

CREATE OR REPLACE PACKAGE BODY pkg_cust AS

FUNCTION f_create(
p_typ IN VARCHAR2, p_frst IN VARCHAR2, p_last IN VARCHAR2, p_mid IN VARCHAR2 DEFAULT NULL,
p_bus IN VARCHAR2 DEFAULT NULL, p_ssn IN VARCHAR2 DEFAULT NULL, p_dob IN DATE DEFAULT NULL,
p_addr1 IN VARCHAR2 DEFAULT NULL, p_addr2 IN VARCHAR2 DEFAULT NULL, p_city IN VARCHAR2 DEFAULT NULL,
p_st IN VARCHAR2 DEFAULT NULL, p_zip IN VARCHAR2 DEFAULT NULL, p_ph_hm IN VARCHAR2 DEFAULT NULL,
p_ph_wk IN VARCHAR2 DEFAULT NULL, p_ph_mb IN VARCHAR2 DEFAULT NULL, p_email IN VARCHAR2 DEFAULT NULL,
p_dl IN VARCHAR2 DEFAULT NULL, p_dl_st IN VARCHAR2 DEFAULT NULL, p_br IN NUMBER DEFAULT NULL
) RETURN NUMBER IS
v_id NUMBER;
v_cnt NUMBER;
v_rec t_cust_rec;
BEGIN
IF p_typ NOT IN ('IND','BUS','TRUST') THEN
raise_application_error(-20101, 'Invalid customer type: ' || p_typ);
END IF;
IF p_typ = 'IND' AND (p_frst IS NULL OR p_last IS NULL) THEN
raise_application_error(-20102, 'First and last name required for individual');
END IF;
IF p_typ = 'BUS' AND p_bus IS NULL THEN
raise_application_error(-20103, 'Business name required');
END IF;
IF p_ssn IS NOT NULL THEN
IF pkg_util.f_valid_ssn(p_ssn) = 'N' THEN
raise_application_error(-20104, 'Invalid SSN/TIN format');
END IF;
SELECT COUNT(*) INTO v_cnt FROM bnk_cust WHERE ssn_tin = p_ssn AND sts_cd != 'CLOSED';
IF v_cnt > 0 THEN
raise_application_error(-20105, 'Duplicate SSN/TIN on file');
END IF;
END IF;
IF p_email IS NOT NULL AND pkg_util.f_valid_email(p_email) = 'N' THEN
raise_application_error(-20106, 'Invalid email format');
END IF;
IF p_dob IS NOT NULL AND p_dob > ADD_MONTHS(SYSDATE, -216) THEN
raise_application_error(-20107, 'Customer must be at least 18');
END IF;
v_id := seq_cust_id.NEXTVAL;
INSERT INTO bnk_cust (cust_id, cust_typ, frst_nm, last_nm, mid_nm, bus_nm, ssn_tin, dob,
addr_1, addr_2, city, st_cd, zip, ph_hm, ph_wk, ph_mb, email, dl_no, dl_st,
risk_rtg, sts_cd, kyc_dt, cip_sts, br_id, cre_dt, cre_usr)
VALUES (v_id, p_typ, UPPER(p_frst), UPPER(p_last), UPPER(p_mid), UPPER(p_bus), p_ssn, p_dob,
p_addr1, p_addr2, p_city, p_st, p_zip, p_ph_hm, p_ph_wk, p_ph_mb, LOWER(p_email),
p_dl, p_dl_st, 'LOW', 'ACTIVE', NULL, 'PENDING', NVL(p_br, pkg_util.g_br), SYSDATE, pkg_util.g_usr);
pkg_util.p_log_aud('BNK_CUST', v_id, 'INSERT', 'New customer: ' || p_last || ', ' || p_frst);
RETURN v_id;
END f_create;

FUNCTION f_get(p_cust_id IN NUMBER) RETURN t_cust_rec IS
v_rec t_cust_rec;
BEGIN
SELECT cust_id, cust_typ, frst_nm, last_nm, mid_nm, bus_nm, ssn_tin, dob,
addr_1, addr_2, city, st_cd, zip, ph_hm, ph_wk, ph_mb, email,
risk_rtg, sts_cd, kyc_dt, cip_sts, br_id, cre_dt
INTO v_rec.cust_id, v_rec.cust_typ, v_rec.frst_nm, v_rec.last_nm, v_rec.mid_nm,
v_rec.bus_nm, v_rec.ssn_tin, v_rec.dob, v_rec.addr_1, v_rec.addr_2,
v_rec.city, v_rec.st_cd, v_rec.zip, v_rec.ph_hm, v_rec.ph_wk, v_rec.ph_mb,
v_rec.email, v_rec.risk_rtg, v_rec.sts_cd, v_rec.kyc_dt, v_rec.cip_sts,
v_rec.br_id, v_rec.cre_dt
FROM bnk_cust WHERE cust_id = p_cust_id;
RETURN v_rec;
EXCEPTION
WHEN NO_DATA_FOUND THEN
raise_application_error(-20110, 'Customer not found: ' || p_cust_id);
END f_get;

FUNCTION f_get_by_ssn(p_ssn IN VARCHAR2) RETURN t_cust_rec IS
v_rec t_cust_rec;
v_id NUMBER;
BEGIN
SELECT cust_id INTO v_id FROM bnk_cust WHERE ssn_tin = p_ssn AND sts_cd != 'CLOSED' AND ROWNUM = 1;
v_rec := f_get(v_id);
RETURN v_rec;
EXCEPTION
WHEN NO_DATA_FOUND THEN
raise_application_error(-20111, 'No customer found for SSN');
END f_get_by_ssn;

PROCEDURE p_update(p_cust_id IN NUMBER, p_field IN VARCHAR2, p_val IN VARCHAR2) IS
v_old VARCHAR2(500);
v_sql VARCHAR2(500);
BEGIN
EXECUTE IMMEDIATE 'SELECT ' || p_field || ' FROM bnk_cust WHERE cust_id = :1' INTO v_old USING p_cust_id;
v_sql := 'UPDATE bnk_cust SET ' || p_field || ' = :1, upd_dt = SYSDATE, upd_usr = :2 WHERE cust_id = :3';
EXECUTE IMMEDIATE v_sql USING p_val, pkg_util.g_usr, p_cust_id;
IF SQL%ROWCOUNT = 0 THEN
raise_application_error(-20112, 'Customer not found for update');
END IF;
pkg_util.p_log_aud('BNK_CUST', p_cust_id, 'UPDATE', p_field || ' changed', v_old, p_val);
EXCEPTION
WHEN OTHERS THEN
IF SQLCODE = -20112 THEN RAISE; END IF;
raise_application_error(-20113, 'Update failed: ' || SQLERRM);
END p_update;

PROCEDURE p_close(p_cust_id IN NUMBER) IS
v_acct_cnt NUMBER;
v_loan_cnt NUMBER;
BEGIN
SELECT COUNT(*) INTO v_acct_cnt FROM bnk_acct WHERE cust_id = p_cust_id AND sts_cd = 'ACTIVE';
IF v_acct_cnt > 0 THEN
raise_application_error(-20114, 'Cannot close customer with ' || v_acct_cnt || ' active accounts');
END IF;
SELECT COUNT(*) INTO v_loan_cnt FROM bnk_loan WHERE cust_id = p_cust_id AND sts_cd = 'ACTIVE';
IF v_loan_cnt > 0 THEN
raise_application_error(-20115, 'Cannot close customer with active loans');
END IF;
UPDATE bnk_cust SET sts_cd = 'CLOSED', upd_dt = SYSDATE, upd_usr = pkg_util.g_usr WHERE cust_id = p_cust_id;
pkg_util.p_log_aud('BNK_CUST', p_cust_id, 'CLOSE', 'Customer closed');
END p_close;

FUNCTION f_search(p_last IN VARCHAR2 DEFAULT NULL, p_frst IN VARCHAR2 DEFAULT NULL, p_ssn IN VARCHAR2 DEFAULT NULL, p_ph IN VARCHAR2 DEFAULT NULL) RETURN t_cust_tbl IS
v_tbl t_cust_tbl;
v_idx NUMBER := 0;
CURSOR c_srch IS
SELECT cust_id, cust_typ, frst_nm, last_nm, mid_nm, bus_nm, ssn_tin, dob,
addr_1, addr_2, city, st_cd, zip, ph_hm, ph_wk, ph_mb, email,
risk_rtg, sts_cd, kyc_dt, cip_sts, br_id, cre_dt
FROM bnk_cust
WHERE (p_last IS NULL OR UPPER(last_nm) LIKE UPPER(p_last) || '%')
AND (p_frst IS NULL OR UPPER(frst_nm) LIKE UPPER(p_frst) || '%')
AND (p_ssn IS NULL OR ssn_tin = p_ssn)
AND (p_ph IS NULL OR ph_hm LIKE '%' || p_ph || '%' OR ph_wk LIKE '%' || p_ph || '%' OR ph_mb LIKE '%' || p_ph || '%')
AND sts_cd != 'CLOSED'
ORDER BY last_nm, frst_nm;
BEGIN
FOR r IN c_srch LOOP
v_idx := v_idx + 1;
v_tbl(v_idx).cust_id := r.cust_id;
v_tbl(v_idx).cust_typ := r.cust_typ;
v_tbl(v_idx).frst_nm := r.frst_nm;
v_tbl(v_idx).last_nm := r.last_nm;
v_tbl(v_idx).mid_nm := r.mid_nm;
v_tbl(v_idx).bus_nm := r.bus_nm;
v_tbl(v_idx).ssn_tin := r.ssn_tin;
v_tbl(v_idx).dob := r.dob;
v_tbl(v_idx).addr_1 := r.addr_1;
v_tbl(v_idx).city := r.city;
v_tbl(v_idx).st_cd := r.st_cd;
v_tbl(v_idx).zip := r.zip;
v_tbl(v_idx).ph_hm := r.ph_hm;
v_tbl(v_idx).email := r.email;
v_tbl(v_idx).risk_rtg := r.risk_rtg;
v_tbl(v_idx).sts_cd := r.sts_cd;
v_tbl(v_idx).cre_dt := r.cre_dt;
EXIT WHEN v_idx >= 200;
END LOOP;
RETURN v_tbl;
END f_search;

PROCEDURE p_merge(p_from_id IN NUMBER, p_to_id IN NUMBER) IS
v_from t_cust_rec;
v_to t_cust_rec;
BEGIN
v_from := f_get(p_from_id);
v_to := f_get(p_to_id);
IF v_from.sts_cd = 'CLOSED' OR v_to.sts_cd = 'CLOSED' THEN
raise_application_error(-20116, 'Cannot merge closed customers');
END IF;
UPDATE bnk_acct SET cust_id = p_to_id, upd_dt = SYSDATE WHERE cust_id = p_from_id;
UPDATE bnk_loan SET cust_id = p_to_id, upd_dt = SYSDATE WHERE cust_id = p_from_id;
UPDATE bnk_cust SET sts_cd = 'MERGED', upd_dt = SYSDATE, upd_usr = pkg_util.g_usr WHERE cust_id = p_from_id;
pkg_util.p_log_aud('BNK_CUST', p_from_id, 'MERGE', 'Merged into ' || p_to_id);
pkg_util.p_log_aud('BNK_CUST', p_to_id, 'MERGE', 'Received merge from ' || p_from_id);
END p_merge;

PROCEDURE p_kyc_update(p_cust_id IN NUMBER, p_sts IN VARCHAR2) IS
BEGIN
UPDATE bnk_cust SET kyc_dt = SYSDATE, upd_dt = SYSDATE, upd_usr = pkg_util.g_usr
WHERE cust_id = p_cust_id;
pkg_util.p_log_aud('BNK_CUST', p_cust_id, 'KYC', 'KYC updated: ' || p_sts);
END p_kyc_update;

PROCEDURE p_cip_verify(p_cust_id IN NUMBER) IS
v_rec t_cust_rec;
v_pass VARCHAR2(1) := 'Y';
BEGIN
v_rec := f_get(p_cust_id);
IF v_rec.ssn_tin IS NULL THEN v_pass := 'N'; END IF;
IF v_rec.dob IS NULL AND v_rec.cust_typ = 'IND' THEN v_pass := 'N'; END IF;
IF v_rec.addr_1 IS NULL THEN v_pass := 'N'; END IF;
IF v_rec.frst_nm IS NULL AND v_rec.bus_nm IS NULL THEN v_pass := 'N'; END IF;
UPDATE bnk_cust SET cip_sts = CASE WHEN v_pass = 'Y' THEN 'VERIFIED' ELSE 'FAILED' END,
upd_dt = SYSDATE, upd_usr = pkg_util.g_usr WHERE cust_id = p_cust_id;
pkg_util.p_log_aud('BNK_CUST', p_cust_id, 'CIP', 'CIP verification: ' || CASE WHEN v_pass = 'Y' THEN 'PASSED' ELSE 'FAILED' END);
END p_cip_verify;

FUNCTION f_risk_score(p_cust_id IN NUMBER) RETURN NUMBER IS
v_score NUMBER := 0;
v_acct_age NUMBER;
v_od_cnt NUMBER;
v_txn_vol NUMBER;
v_high_txn NUMBER;
BEGIN
SELECT NVL(SYSDATE - MIN(open_dt), 0) INTO v_acct_age FROM bnk_acct WHERE cust_id = p_cust_id;
IF v_acct_age < 90 THEN v_score := v_score + 20;
ELSIF v_acct_age < 365 THEN v_score := v_score + 10;
END IF;
SELECT COUNT(*) INTO v_od_cnt FROM bnk_txn t JOIN bnk_acct a ON a.acct_id = t.acct_id
WHERE a.cust_id = p_cust_id AND t.txn_typ = 'OD_FEE' AND t.txn_dt > SYSDATE - 180;
v_score := v_score + LEAST(v_od_cnt * 5, 25);
SELECT NVL(SUM(ABS(t.txn_amt)),0) INTO v_txn_vol FROM bnk_txn t JOIN bnk_acct a ON a.acct_id = t.acct_id
WHERE a.cust_id = p_cust_id AND t.txn_dt > SYSDATE - 90;
IF v_txn_vol > 500000 THEN v_score := v_score + 15;
ELSIF v_txn_vol > 100000 THEN v_score := v_score + 10;
END IF;
SELECT COUNT(*) INTO v_high_txn FROM bnk_txn t JOIN bnk_acct a ON a.acct_id = t.acct_id
WHERE a.cust_id = p_cust_id AND ABS(t.txn_amt) > 10000 AND t.txn_dt > SYSDATE - 30;
v_score := v_score + LEAST(v_high_txn * 3, 15);
RETURN LEAST(v_score, 100);
EXCEPTION
WHEN OTHERS THEN RETURN 50;
END f_risk_score;

PROCEDURE p_update_risk(p_cust_id IN NUMBER) IS
v_score NUMBER;
v_rtg VARCHAR2(10);
BEGIN
v_score := f_risk_score(p_cust_id);
IF v_score >= 70 THEN v_rtg := 'HIGH';
ELSIF v_score >= 40 THEN v_rtg := 'MEDIUM';
ELSE v_rtg := 'LOW';
END IF;
UPDATE bnk_cust SET risk_rtg = v_rtg, upd_dt = SYSDATE WHERE cust_id = p_cust_id;
pkg_util.p_log_aud('BNK_CUST', p_cust_id, 'RISK', 'Risk updated: ' || v_rtg || ' (score=' || v_score || ')');
END p_update_risk;

FUNCTION f_get_accts(p_cust_id IN NUMBER) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT acct_id, acct_no, acct_typ, cur_bal, avl_bal, sts_cd, open_dt
FROM bnk_acct WHERE cust_id = p_cust_id ORDER BY acct_typ, acct_no;
RETURN v_rc;
END f_get_accts;

FUNCTION f_get_loans(p_cust_id IN NUMBER) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT loan_id, loan_no, loan_typ, orig_amt, cur_bal, int_rt, pmt_amt, sts_cd, mat_dt
FROM bnk_loan WHERE cust_id = p_cust_id ORDER BY loan_typ, loan_no;
RETURN v_rc;
END f_get_loans;

FUNCTION f_total_deposits(p_cust_id IN NUMBER) RETURN NUMBER IS
v_tot NUMBER;
BEGIN
SELECT NVL(SUM(cur_bal), 0) INTO v_tot FROM bnk_acct
WHERE cust_id = p_cust_id AND sts_cd = 'ACTIVE' AND acct_typ IN ('DDA','SAV','MMA','CD');
RETURN v_tot;
END f_total_deposits;

FUNCTION f_total_loans(p_cust_id IN NUMBER) RETURN NUMBER IS
v_tot NUMBER;
BEGIN
SELECT NVL(SUM(cur_bal), 0) INTO v_tot FROM bnk_loan WHERE cust_id = p_cust_id AND sts_cd = 'ACTIVE';
RETURN v_tot;
END f_total_loans;

PROCEDURE p_validate(p_rec IN t_cust_rec) IS
BEGIN
IF p_rec.cust_typ = 'IND' AND p_rec.frst_nm IS NULL THEN
raise_application_error(-20120, 'First name required');
END IF;
IF p_rec.cust_typ = 'IND' AND p_rec.last_nm IS NULL THEN
raise_application_error(-20121, 'Last name required');
END IF;
IF p_rec.ssn_tin IS NOT NULL AND pkg_util.f_valid_ssn(p_rec.ssn_tin) = 'N' THEN
raise_application_error(-20122, 'Invalid SSN');
END IF;
IF p_rec.email IS NOT NULL AND pkg_util.f_valid_email(p_rec.email) = 'N' THEN
raise_application_error(-20123, 'Invalid email');
END IF;
END p_validate;

END pkg_cust;
/

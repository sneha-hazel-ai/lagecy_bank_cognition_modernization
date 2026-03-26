CREATE OR REPLACE PACKAGE pkg_sec AS
FUNCTION f_login(p_usr IN VARCHAR2, p_pwd IN VARCHAR2) RETURN VARCHAR2;
PROCEDURE p_logout;
PROCEDURE p_chg_pwd(p_usr IN VARCHAR2, p_old_pwd IN VARCHAR2, p_new_pwd IN VARCHAR2);
PROCEDURE p_reset_pwd(p_usr IN VARCHAR2, p_new_pwd IN VARCHAR2);
PROCEDURE p_lock_usr(p_usr IN VARCHAR2);
PROCEDURE p_unlock_usr(p_usr IN VARCHAR2);
FUNCTION f_has_role(p_usr IN VARCHAR2, p_role IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_chk_perm(p_usr IN VARCHAR2, p_action IN VARCHAR2) RETURN VARCHAR2;
PROCEDURE p_create_usr(p_usr IN VARCHAR2, p_nm IN VARCHAR2, p_role IN VARCHAR2, p_br IN NUMBER DEFAULT NULL, p_pwd IN VARCHAR2 DEFAULT NULL);
PROCEDURE p_disable_usr(p_usr IN VARCHAR2);
FUNCTION f_get_active_users RETURN SYS_REFCURSOR;
FUNCTION f_get_login_hist(p_usr IN VARCHAR2, p_days IN NUMBER DEFAULT 30) RETURN SYS_REFCURSOR;
PROCEDURE p_pwd_policy_chk(p_pwd IN VARCHAR2);
END pkg_sec;
/

CREATE OR REPLACE PACKAGE BODY pkg_sec AS

FUNCTION f_hash_pwd(p_pwd IN VARCHAR2, p_salt IN VARCHAR2) RETURN VARCHAR2 IS
v_raw RAW(2000);
BEGIN
v_raw := UTL_RAW.CAST_TO_RAW(p_pwd || p_salt);
RETURN RAWTOHEX(DBMS_CRYPTO.HASH(v_raw, DBMS_CRYPTO.HASH_SH256));
EXCEPTION
WHEN OTHERS THEN
RETURN RAWTOHEX(UTL_RAW.CAST_TO_RAW(p_pwd || p_salt));
END f_hash_pwd;

FUNCTION f_login(p_usr IN VARCHAR2, p_pwd IN VARCHAR2) RETURN VARCHAR2 IS
v_hash VARCHAR2(200);
v_stored VARCHAR2(200);
v_active VARCHAR2(1);
v_fail NUMBER;
v_lock DATE;
v_role VARCHAR2(20);
v_br NUMBER;
BEGIN
BEGIN
SELECT pwd_hash, is_active, fail_cnt, lock_dt, role_cd, br_id
INTO v_stored, v_active, v_fail, v_lock, v_role, v_br
FROM bnk_usr WHERE usr_id = UPPER(p_usr);
EXCEPTION
WHEN NO_DATA_FOUND THEN
pkg_util.p_log_aud('BNK_USR', NULL, 'LOGIN_FAIL', 'Unknown user: ' || p_usr);
RETURN 'INVALID';
END;
IF v_active = 'N' THEN
pkg_util.p_log_aud('BNK_USR', NULL, 'LOGIN_FAIL', 'Disabled user: ' || p_usr);
RETURN 'DISABLED';
END IF;
IF v_lock IS NOT NULL AND v_lock > SYSDATE - 1/48 THEN
RETURN 'LOCKED';
END IF;
v_hash := f_hash_pwd(p_pwd, UPPER(p_usr));
IF v_hash != v_stored THEN
UPDATE bnk_usr SET fail_cnt = fail_cnt + 1,
lock_dt = CASE WHEN fail_cnt + 1 >= 5 THEN SYSDATE ELSE lock_dt END,
upd_dt = SYSDATE WHERE usr_id = UPPER(p_usr);
COMMIT;
pkg_util.p_log_aud('BNK_USR', NULL, 'LOGIN_FAIL', 'Bad password: ' || p_usr || ' attempt ' || (v_fail + 1));
IF v_fail + 1 >= 5 THEN RETURN 'LOCKED'; END IF;
RETURN 'INVALID';
END IF;
UPDATE bnk_usr SET last_login = SYSDATE, fail_cnt = 0, lock_dt = NULL, upd_dt = SYSDATE WHERE usr_id = UPPER(p_usr);
COMMIT;
pkg_util.g_usr := UPPER(p_usr);
pkg_util.g_br := v_br;
pkg_util.g_dt := SYSDATE;
pkg_util.g_bus_dt := pkg_util.f_get_bus_dt;
pkg_util.p_log_aud('BNK_USR', NULL, 'LOGIN', 'User logged in: ' || p_usr);
RETURN 'OK';
END f_login;

PROCEDURE p_logout IS
BEGIN
IF pkg_util.g_usr IS NOT NULL THEN
pkg_util.p_log_aud('BNK_USR', NULL, 'LOGOUT', 'User logged out: ' || pkg_util.g_usr);
END IF;
pkg_util.g_usr := NULL;
pkg_util.g_br := NULL;
END p_logout;

PROCEDURE p_chg_pwd(p_usr IN VARCHAR2, p_old_pwd IN VARCHAR2, p_new_pwd IN VARCHAR2) IS
v_hash VARCHAR2(200);
v_stored VARCHAR2(200);
BEGIN
SELECT pwd_hash INTO v_stored FROM bnk_usr WHERE usr_id = UPPER(p_usr);
v_hash := f_hash_pwd(p_old_pwd, UPPER(p_usr));
IF v_hash != v_stored THEN
raise_application_error(-20701, 'Current password incorrect');
END IF;
p_pwd_policy_chk(p_new_pwd);
v_hash := f_hash_pwd(p_new_pwd, UPPER(p_usr));
IF v_hash = v_stored THEN
raise_application_error(-20702, 'New password cannot be same as current');
END IF;
UPDATE bnk_usr SET pwd_hash = v_hash, pwd_exp_dt = SYSDATE + 90, upd_dt = SYSDATE WHERE usr_id = UPPER(p_usr);
pkg_util.p_log_aud('BNK_USR', NULL, 'PWD_CHANGE', 'Password changed: ' || p_usr);
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20703, 'User not found');
END p_chg_pwd;

PROCEDURE p_reset_pwd(p_usr IN VARCHAR2, p_new_pwd IN VARCHAR2) IS
v_hash VARCHAR2(200);
BEGIN
p_pwd_policy_chk(p_new_pwd);
v_hash := f_hash_pwd(p_new_pwd, UPPER(p_usr));
UPDATE bnk_usr SET pwd_hash = v_hash, pwd_exp_dt = SYSDATE + 1, fail_cnt = 0, lock_dt = NULL, upd_dt = SYSDATE
WHERE usr_id = UPPER(p_usr);
IF SQL%ROWCOUNT = 0 THEN raise_application_error(-20704, 'User not found'); END IF;
pkg_util.p_log_aud('BNK_USR', NULL, 'PWD_RESET', 'Password reset: ' || p_usr || ' by ' || pkg_util.g_usr);
END p_reset_pwd;

PROCEDURE p_lock_usr(p_usr IN VARCHAR2) IS
BEGIN
UPDATE bnk_usr SET lock_dt = SYSDATE, upd_dt = SYSDATE WHERE usr_id = UPPER(p_usr);
pkg_util.p_log_aud('BNK_USR', NULL, 'LOCK', 'User locked: ' || p_usr);
END p_lock_usr;

PROCEDURE p_unlock_usr(p_usr IN VARCHAR2) IS
BEGIN
UPDATE bnk_usr SET lock_dt = NULL, fail_cnt = 0, upd_dt = SYSDATE WHERE usr_id = UPPER(p_usr);
pkg_util.p_log_aud('BNK_USR', NULL, 'UNLOCK', 'User unlocked: ' || p_usr);
END p_unlock_usr;

FUNCTION f_has_role(p_usr IN VARCHAR2, p_role IN VARCHAR2) RETURN VARCHAR2 IS
v_role VARCHAR2(20);
BEGIN
SELECT role_cd INTO v_role FROM bnk_usr WHERE usr_id = UPPER(p_usr);
IF v_role = 'ADMIN' THEN RETURN 'Y'; END IF;
IF v_role = p_role THEN RETURN 'Y'; END IF;
RETURN 'N';
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'N';
END f_has_role;

FUNCTION f_chk_perm(p_usr IN VARCHAR2, p_action IN VARCHAR2) RETURN VARCHAR2 IS
v_role VARCHAR2(20);
BEGIN
SELECT role_cd INTO v_role FROM bnk_usr WHERE usr_id = UPPER(p_usr);
IF v_role = 'ADMIN' THEN RETURN 'Y'; END IF;
CASE p_action
WHEN 'WIRE_APPROVE' THEN
IF v_role IN ('MANAGER','OFFICER') THEN RETURN 'Y'; END IF;
WHEN 'LOAN_APPROVE' THEN
IF v_role IN ('MANAGER','OFFICER','LENDER') THEN RETURN 'Y'; END IF;
WHEN 'ACCT_CLOSE' THEN
IF v_role IN ('MANAGER','OFFICER','TELLER_SR') THEN RETURN 'Y'; END IF;
WHEN 'CUST_CREATE' THEN
IF v_role IN ('MANAGER','OFFICER','TELLER','TELLER_SR','CSR') THEN RETURN 'Y'; END IF;
WHEN 'TXN_VOID' THEN
IF v_role IN ('MANAGER','OFFICER','TELLER_SR') THEN RETURN 'Y'; END IF;
WHEN 'TXN_REVERSE' THEN
IF v_role IN ('MANAGER','OFFICER') THEN RETURN 'Y'; END IF;
WHEN 'GL_POST' THEN
IF v_role IN ('MANAGER','OFFICER','ACCT') THEN RETURN 'Y'; END IF;
WHEN 'RPT_RUN' THEN
IF v_role IN ('MANAGER','OFFICER','ACCT','AUDIT') THEN RETURN 'Y'; END IF;
WHEN 'USR_MANAGE' THEN
IF v_role = 'ADMIN' THEN RETURN 'Y'; END IF;
ELSE
RETURN 'N';
END CASE;
RETURN 'N';
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'N';
END f_chk_perm;

PROCEDURE p_create_usr(p_usr IN VARCHAR2, p_nm IN VARCHAR2, p_role IN VARCHAR2, p_br IN NUMBER DEFAULT NULL, p_pwd IN VARCHAR2 DEFAULT NULL) IS
v_hash VARCHAR2(200);
v_pwd VARCHAR2(100);
BEGIN
IF f_chk_perm(pkg_util.g_usr, 'USR_MANAGE') = 'N' THEN
raise_application_error(-20705, 'Not authorized to manage users');
END IF;
v_pwd := NVL(p_pwd, 'Temp1234!');
p_pwd_policy_chk(v_pwd);
v_hash := f_hash_pwd(v_pwd, UPPER(p_usr));
INSERT INTO bnk_usr (usr_id, usr_nm, pwd_hash, role_cd, br_id, is_active, pwd_exp_dt, cre_dt)
VALUES (UPPER(p_usr), p_nm, v_hash, p_role, p_br, 'Y', SYSDATE + 1, SYSDATE);
pkg_util.p_log_aud('BNK_USR', NULL, 'CREATE', 'User created: ' || p_usr || ' role=' || p_role);
END p_create_usr;

PROCEDURE p_disable_usr(p_usr IN VARCHAR2) IS
BEGIN
UPDATE bnk_usr SET is_active = 'N', upd_dt = SYSDATE WHERE usr_id = UPPER(p_usr);
pkg_util.p_log_aud('BNK_USR', NULL, 'DISABLE', 'User disabled: ' || p_usr);
END p_disable_usr;

FUNCTION f_get_active_users RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT usr_id, usr_nm, role_cd, br_id, last_login, lock_dt, pwd_exp_dt
FROM bnk_usr WHERE is_active = 'Y' ORDER BY usr_nm;
RETURN v_rc;
END f_get_active_users;

FUNCTION f_get_login_hist(p_usr IN VARCHAR2, p_days IN NUMBER DEFAULT 30) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT aud_id, act_cd, act_desc, aud_dt
FROM bnk_aud WHERE tbl_nm = 'BNK_USR' AND act_cd LIKE 'LOGIN%'
AND (p_usr IS NULL OR act_desc LIKE '%' || p_usr || '%')
AND aud_dt > SYSDATE - p_days ORDER BY aud_dt DESC;
RETURN v_rc;
END f_get_login_hist;

PROCEDURE p_pwd_policy_chk(p_pwd IN VARCHAR2) IS
BEGIN
IF LENGTH(p_pwd) < 8 THEN raise_application_error(-20710, 'Password must be at least 8 characters'); END IF;
IF NOT REGEXP_LIKE(p_pwd, '[A-Z]') THEN raise_application_error(-20711, 'Password must contain uppercase letter'); END IF;
IF NOT REGEXP_LIKE(p_pwd, '[a-z]') THEN raise_application_error(-20712, 'Password must contain lowercase letter'); END IF;
IF NOT REGEXP_LIKE(p_pwd, '[0-9]') THEN raise_application_error(-20713, 'Password must contain digit'); END IF;
IF NOT REGEXP_LIKE(p_pwd, '[!@#$%^&*()_+]') THEN raise_application_error(-20714, 'Password must contain special character'); END IF;
END p_pwd_policy_chk;

END pkg_sec;
/

CREATE OR REPLACE PACKAGE pkg_util AS
g_usr VARCHAR2(30);
g_br NUMBER(6);
g_dt DATE;
g_bus_dt DATE;
FUNCTION f_get_bus_dt RETURN DATE;
FUNCTION f_is_bus_day(p_dt IN DATE) RETURN VARCHAR2;
FUNCTION f_next_bus_day(p_dt IN DATE) RETURN DATE;
FUNCTION f_gen_acct_no(p_typ IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_luhn_chk(p_no IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_valid_ssn(p_ssn IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_valid_email(p_email IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_valid_phone(p_ph IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_valid_aba(p_aba IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_mask_ssn(p_ssn IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_mask_acct(p_acct IN VARCHAR2) RETURN VARCHAR2;
PROCEDURE p_log_aud(p_tbl IN VARCHAR2, p_id IN NUMBER, p_act IN VARCHAR2, p_desc IN VARCHAR2, p_old IN VARCHAR2 DEFAULT NULL, p_new IN VARCHAR2 DEFAULT NULL);
PROCEDURE p_gen_alert(p_typ IN VARCHAR2, p_lvl IN VARCHAR2, p_msg IN VARCHAR2, p_ref_typ IN VARCHAR2 DEFAULT NULL, p_ref_id IN NUMBER DEFAULT NULL);
FUNCTION f_lkp_val(p_typ IN VARCHAR2, p_cd IN VARCHAR2) RETURN VARCHAR2;
FUNCTION f_fmt_amt(p_amt IN NUMBER) RETURN VARCHAR2;
FUNCTION f_strip_non_num(p_str IN VARCHAR2) RETURN VARCHAR2;
END pkg_util;
/

CREATE OR REPLACE PACKAGE BODY pkg_util AS

FUNCTION f_get_bus_dt RETURN DATE IS
v_dt DATE;
BEGIN
v_dt := TRUNC(SYSDATE);
WHILE f_is_bus_day(v_dt) = 'N' LOOP
v_dt := v_dt - 1;
END LOOP;
RETURN v_dt;
END f_get_bus_dt;

FUNCTION f_is_bus_day(p_dt IN DATE) RETURN VARCHAR2 IS
v_dow NUMBER;
v_cnt NUMBER;
BEGIN
v_dow := TO_NUMBER(TO_CHAR(p_dt, 'D'));
IF v_dow IN (1, 7) THEN RETURN 'N'; END IF;
SELECT COUNT(*) INTO v_cnt FROM bnk_lkp
WHERE lkp_typ = 'HOLIDAY' AND lkp_cd = TO_CHAR(p_dt, 'YYYYMMDD') AND is_active = 'Y';
IF v_cnt > 0 THEN RETURN 'N'; END IF;
RETURN 'Y';
END f_is_bus_day;

FUNCTION f_next_bus_day(p_dt IN DATE) RETURN DATE IS
v_dt DATE := p_dt + 1;
BEGIN
WHILE f_is_bus_day(v_dt) = 'N' LOOP
v_dt := v_dt + 1;
END LOOP;
RETURN v_dt;
END f_next_bus_day;

FUNCTION f_gen_acct_no(p_typ IN VARCHAR2) RETURN VARCHAR2 IS
v_pfx VARCHAR2(4);
v_seq NUMBER;
v_base VARCHAR2(20);
v_chk VARCHAR2(1);
BEGIN
CASE p_typ
WHEN 'DDA' THEN v_pfx := '1010';
WHEN 'SAV' THEN v_pfx := '2020';
WHEN 'MMA' THEN v_pfx := '3030';
WHEN 'CD' THEN v_pfx := '4040';
WHEN 'LOAN' THEN v_pfx := '5050';
ELSE v_pfx := '9090';
END CASE;
SELECT seq_acct_id.NEXTVAL INTO v_seq FROM DUAL;
v_base := v_pfx || LPAD(TO_CHAR(v_seq), 5, '0');
v_chk := f_luhn_chk(v_base);
RETURN v_base || v_chk;
END f_gen_acct_no;

FUNCTION f_luhn_chk(p_no IN VARCHAR2) RETURN VARCHAR2 IS
v_sum NUMBER := 0;
v_dig NUMBER;
v_dbl NUMBER;
v_len NUMBER;
BEGIN
v_len := LENGTH(p_no);
FOR i IN REVERSE 1..v_len LOOP
v_dig := TO_NUMBER(SUBSTR(p_no, i, 1));
IF MOD(v_len - i, 2) = 0 THEN
v_dbl := v_dig * 2;
IF v_dbl > 9 THEN v_dbl := v_dbl - 9; END IF;
v_sum := v_sum + v_dbl;
ELSE
v_sum := v_sum + v_dig;
END IF;
END LOOP;
RETURN TO_CHAR(MOD(10 - MOD(v_sum, 10), 10));
END f_luhn_chk;

FUNCTION f_valid_ssn(p_ssn IN VARCHAR2) RETURN VARCHAR2 IS
v_clean VARCHAR2(20);
BEGIN
IF p_ssn IS NULL THEN RETURN 'N'; END IF;
v_clean := f_strip_non_num(p_ssn);
IF LENGTH(v_clean) != 9 THEN RETURN 'N'; END IF;
IF SUBSTR(v_clean,1,3) = '000' THEN RETURN 'N'; END IF;
IF SUBSTR(v_clean,1,3) = '666' THEN RETURN 'N'; END IF;
IF SUBSTR(v_clean,1,1) = '9' THEN RETURN 'N'; END IF;
IF SUBSTR(v_clean,4,2) = '00' THEN RETURN 'N'; END IF;
IF SUBSTR(v_clean,6,4) = '0000' THEN RETURN 'N'; END IF;
RETURN 'Y';
END f_valid_ssn;

FUNCTION f_valid_email(p_email IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
IF p_email IS NULL THEN RETURN 'N'; END IF;
IF INSTR(p_email, '@') = 0 THEN RETURN 'N'; END IF;
IF INSTR(p_email, '.', INSTR(p_email, '@')) = 0 THEN RETURN 'N'; END IF;
IF LENGTH(p_email) < 5 THEN RETURN 'N'; END IF;
RETURN 'Y';
END f_valid_email;

FUNCTION f_valid_phone(p_ph IN VARCHAR2) RETURN VARCHAR2 IS
v_clean VARCHAR2(20);
BEGIN
IF p_ph IS NULL THEN RETURN 'N'; END IF;
v_clean := f_strip_non_num(p_ph);
IF LENGTH(v_clean) NOT IN (10, 11) THEN RETURN 'N'; END IF;
RETURN 'Y';
END f_valid_phone;

FUNCTION f_valid_aba(p_aba IN VARCHAR2) RETURN VARCHAR2 IS
v_sum NUMBER := 0;
BEGIN
IF p_aba IS NULL OR LENGTH(p_aba) != 9 THEN RETURN 'N'; END IF;
FOR i IN 1..9 LOOP
IF NOT REGEXP_LIKE(SUBSTR(p_aba,i,1), '\d') THEN RETURN 'N'; END IF;
END LOOP;
v_sum := 3 * (TO_NUMBER(SUBSTR(p_aba,1,1)) + TO_NUMBER(SUBSTR(p_aba,4,1)) + TO_NUMBER(SUBSTR(p_aba,7,1)))
+ 7 * (TO_NUMBER(SUBSTR(p_aba,2,1)) + TO_NUMBER(SUBSTR(p_aba,5,1)) + TO_NUMBER(SUBSTR(p_aba,8,1)))
+ (TO_NUMBER(SUBSTR(p_aba,3,1)) + TO_NUMBER(SUBSTR(p_aba,6,1)) + TO_NUMBER(SUBSTR(p_aba,9,1)));
IF MOD(v_sum, 10) != 0 THEN RETURN 'N'; END IF;
RETURN 'Y';
END f_valid_aba;

FUNCTION f_mask_ssn(p_ssn IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
IF p_ssn IS NULL OR LENGTH(p_ssn) < 4 THEN RETURN '***'; END IF;
RETURN 'XXX-XX-' || SUBSTR(p_ssn, LENGTH(p_ssn) - 3);
END f_mask_ssn;

FUNCTION f_mask_acct(p_acct IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
IF p_acct IS NULL OR LENGTH(p_acct) < 4 THEN RETURN '****'; END IF;
RETURN LPAD('', LENGTH(p_acct) - 4, '*') || SUBSTR(p_acct, LENGTH(p_acct) - 3);
END f_mask_acct;

PROCEDURE p_log_aud(p_tbl IN VARCHAR2, p_id IN NUMBER, p_act IN VARCHAR2, p_desc IN VARCHAR2, p_old IN VARCHAR2 DEFAULT NULL, p_new IN VARCHAR2 DEFAULT NULL) IS
PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, p_tbl, p_id, p_act, SUBSTR(p_desc, 1, 2000), SUBSTR(p_old, 1, 2000), SUBSTR(p_new, 1, 2000), NVL(g_usr, USER), SYSDATE);
COMMIT;
EXCEPTION
WHEN OTHERS THEN ROLLBACK;
END p_log_aud;

PROCEDURE p_gen_alert(p_typ IN VARCHAR2, p_lvl IN VARCHAR2, p_msg IN VARCHAR2, p_ref_typ IN VARCHAR2 DEFAULT NULL, p_ref_id IN NUMBER DEFAULT NULL) IS
PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
INSERT INTO bnk_alert (alert_id, alert_typ, alert_lvl, alert_msg, ref_typ, ref_id, cre_dt, sts_cd)
VALUES (seq_alert_id.NEXTVAL, p_typ, p_lvl, SUBSTR(p_msg, 1, 4000), p_ref_typ, p_ref_id, SYSDATE, 'NEW');
COMMIT;
EXCEPTION
WHEN OTHERS THEN ROLLBACK;
END p_gen_alert;

FUNCTION f_lkp_val(p_typ IN VARCHAR2, p_cd IN VARCHAR2) RETURN VARCHAR2 IS
v_val VARCHAR2(500);
BEGIN
SELECT lkp_val INTO v_val FROM bnk_lkp WHERE lkp_typ = p_typ AND lkp_cd = p_cd AND is_active = 'Y';
RETURN v_val;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN NULL;
END f_lkp_val;

FUNCTION f_fmt_amt(p_amt IN NUMBER) RETURN VARCHAR2 IS
BEGIN
RETURN TO_CHAR(NVL(p_amt, 0), 'FM$999,999,999,990.00');
END f_fmt_amt;

FUNCTION f_strip_non_num(p_str IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
RETURN REGEXP_REPLACE(p_str, '[^0-9]', '');
END f_strip_non_num;

END pkg_util;
/

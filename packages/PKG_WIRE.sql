CREATE OR REPLACE PACKAGE pkg_wire AS
TYPE t_wire_rec IS RECORD (
wire_id NUMBER, acct_id NUMBER, wire_typ VARCHAR2(10), wire_dir VARCHAR2(3),
amt NUMBER, ben_nm VARCHAR2(200), ben_acct VARCHAR2(30), ben_aba VARCHAR2(9),
ben_bank VARCHAR2(200), orig_nm VARCHAR2(200), orig_acct VARCHAR2(30), orig_aba VARCHAR2(9),
memo VARCHAR2(500), sts_cd VARCHAR2(20), appr_usr VARCHAR2(30), appr_dt DATE, cre_dt DATE
);
FUNCTION f_initiate(
p_acct_id IN NUMBER, p_amt IN NUMBER, p_ben_nm IN VARCHAR2, p_ben_acct IN VARCHAR2,
p_ben_aba IN VARCHAR2, p_ben_bank IN VARCHAR2 DEFAULT NULL, p_memo IN VARCHAR2 DEFAULT NULL,
p_wire_typ IN VARCHAR2 DEFAULT 'DOM'
) RETURN NUMBER;
PROCEDURE p_approve(p_wire_id IN NUMBER);
PROCEDURE p_reject(p_wire_id IN NUMBER, p_reason IN VARCHAR2);
PROCEDURE p_process(p_wire_id IN NUMBER);
PROCEDURE p_receive(
p_acct_id IN NUMBER, p_amt IN NUMBER, p_orig_nm IN VARCHAR2, p_orig_acct IN VARCHAR2,
p_orig_aba IN VARCHAR2, p_memo IN VARCHAR2 DEFAULT NULL
);
FUNCTION f_get(p_wire_id IN NUMBER) RETURN t_wire_rec;
FUNCTION f_search(p_acct_id IN NUMBER DEFAULT NULL, p_sts IN VARCHAR2 DEFAULT NULL, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR;
PROCEDURE p_ofac_screen(p_wire_id IN NUMBER);
FUNCTION f_pending_approvals RETURN SYS_REFCURSOR;
END pkg_wire;
/

CREATE OR REPLACE PACKAGE BODY pkg_wire AS

FUNCTION f_initiate(
p_acct_id IN NUMBER, p_amt IN NUMBER, p_ben_nm IN VARCHAR2, p_ben_acct IN VARCHAR2,
p_ben_aba IN VARCHAR2, p_ben_bank IN VARCHAR2 DEFAULT NULL, p_memo IN VARCHAR2 DEFAULT NULL,
p_wire_typ IN VARCHAR2 DEFAULT 'DOM'
) RETURN NUMBER IS
v_id NUMBER;
v_acct pkg_acct.t_acct_rec;
v_cust_nm VARCHAR2(200);
BEGIN
v_acct := pkg_acct.f_get(p_acct_id);
IF v_acct.sts_cd != 'ACTIVE' THEN raise_application_error(-20601, 'Account not active for wire'); END IF;
IF p_amt <= 0 THEN raise_application_error(-20602, 'Wire amount must be positive'); END IF;
IF p_amt > v_acct.avl_bal THEN raise_application_error(-20603, 'Insufficient available balance'); END IF;
IF p_ben_nm IS NULL THEN raise_application_error(-20604, 'Beneficiary name required'); END IF;
IF p_ben_acct IS NULL THEN raise_application_error(-20605, 'Beneficiary account required'); END IF;
IF p_wire_typ = 'DOM' AND pkg_util.f_valid_aba(p_ben_aba) = 'N' THEN
raise_application_error(-20606, 'Invalid ABA routing number');
END IF;
SELECT CASE WHEN c.cust_typ = 'IND' THEN c.frst_nm || ' ' || c.last_nm ELSE c.bus_nm END
INTO v_cust_nm FROM bnk_cust c WHERE c.cust_id = v_acct.cust_id;
v_id := seq_wire_id.NEXTVAL;
INSERT INTO bnk_wire (wire_id, acct_id, wire_typ, wire_dir, amt, ben_nm, ben_acct, ben_aba, ben_bank,
orig_nm, orig_acct, orig_aba, memo, sts_cd, cre_dt, cre_usr)
VALUES (v_id, p_acct_id, p_wire_typ, 'OUT', p_amt, UPPER(p_ben_nm), p_ben_acct, p_ben_aba,
p_ben_bank, v_cust_nm, v_acct.acct_no,
(SELECT aba_no FROM bnk_branch WHERE br_id = v_acct.br_id),
p_memo, 'PENDING', SYSDATE, pkg_util.g_usr);
pkg_acct.p_add_hold(p_acct_id, p_amt, 'WIRE_HOLD', 1, 'Pending wire ' || v_id);
p_ofac_screen(v_id);
pkg_util.p_log_aud('BNK_WIRE', v_id, 'INITIATE', 'Wire initiated: ' || p_amt || ' to ' || p_ben_nm);
IF p_amt >= 3000 THEN
pkg_util.p_gen_alert('WIRE_REVIEW', CASE WHEN p_amt >= 10000 THEN 'HIGH' ELSE 'MEDIUM' END,
'Wire ' || v_id || ': ' || p_amt || ' to ' || p_ben_nm, 'WIRE', v_id);
END IF;
RETURN v_id;
END f_initiate;

PROCEDURE p_approve(p_wire_id IN NUMBER) IS
v_rec t_wire_rec;
BEGIN
v_rec := f_get(p_wire_id);
IF v_rec.sts_cd != 'PENDING' THEN raise_application_error(-20607, 'Wire not in pending status'); END IF;
IF v_rec.cre_usr = pkg_util.g_usr THEN raise_application_error(-20608, 'Cannot approve own wire'); END IF;
UPDATE bnk_wire SET sts_cd = 'APPROVED', appr_usr = pkg_util.g_usr, appr_dt = SYSDATE
WHERE wire_id = p_wire_id;
pkg_util.p_log_aud('BNK_WIRE', p_wire_id, 'APPROVE', 'Wire approved by ' || pkg_util.g_usr);
p_process(p_wire_id);
END p_approve;

PROCEDURE p_reject(p_wire_id IN NUMBER, p_reason IN VARCHAR2) IS
v_rec t_wire_rec;
BEGIN
v_rec := f_get(p_wire_id);
IF v_rec.sts_cd != 'PENDING' THEN raise_application_error(-20609, 'Wire not in pending status'); END IF;
UPDATE bnk_wire SET sts_cd = 'REJECTED', memo = memo || ' [REJECTED: ' || p_reason || ']'
WHERE wire_id = p_wire_id;
DECLARE
CURSOR c_holds IS SELECT hold_id FROM bnk_acct_hold WHERE acct_id = v_rec.acct_id AND hold_typ = 'WIRE_HOLD' AND sts_cd = 'ACTIVE';
BEGIN
FOR r IN c_holds LOOP pkg_acct.p_rel_hold(r.hold_id); END LOOP;
END;
pkg_util.p_log_aud('BNK_WIRE', p_wire_id, 'REJECT', 'Wire rejected: ' || p_reason);
END p_reject;

PROCEDURE p_process(p_wire_id IN NUMBER) IS
v_rec t_wire_rec;
v_txn_id NUMBER;
BEGIN
v_rec := f_get(p_wire_id);
IF v_rec.sts_cd NOT IN ('APPROVED','PENDING') THEN raise_application_error(-20610, 'Wire not processable'); END IF;
v_txn_id := seq_txn_id.NEXTVAL;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, ref_no, descr, sts_cd, usr_id)
VALUES (v_txn_id, v_rec.acct_id, 'WIRE_OUT', -v_rec.amt, SYSDATE, SYSDATE, SYSDATE,
'W' || p_wire_id, 'Wire to ' || v_rec.ben_nm, 'POSTED', pkg_util.g_usr);
pkg_acct.p_update_bal(v_rec.acct_id, -v_rec.amt, 'WIRE');
DECLARE
CURSOR c_holds IS SELECT hold_id FROM bnk_acct_hold WHERE acct_id = v_rec.acct_id AND hold_typ = 'WIRE_HOLD' AND sts_cd = 'ACTIVE';
BEGIN
FOR r IN c_holds LOOP pkg_acct.p_rel_hold(r.hold_id); END LOOP;
END;
UPDATE bnk_wire SET sts_cd = 'SENT' WHERE wire_id = p_wire_id;
INSERT INTO bnk_fee_txn (fee_id, acct_id, fee_typ, fee_amt, fee_dt, ref_id)
VALUES (seq_fee_id.NEXTVAL, v_rec.acct_id, 'WIRE_FEE',
CASE WHEN v_rec.wire_typ = 'DOM' THEN 25 ELSE 45 END, SYSDATE, p_wire_id);
pkg_gl.p_post_pair('1010', '2100', v_rec.amt, 'Wire ' || p_wire_id, 'WIRE', p_wire_id);
pkg_util.p_log_aud('BNK_WIRE', p_wire_id, 'PROCESS', 'Wire processed: ' || v_rec.amt);
END p_process;

PROCEDURE p_receive(
p_acct_id IN NUMBER, p_amt IN NUMBER, p_orig_nm IN VARCHAR2, p_orig_acct IN VARCHAR2,
p_orig_aba IN VARCHAR2, p_memo IN VARCHAR2 DEFAULT NULL
) IS
v_id NUMBER;
v_txn_id NUMBER;
BEGIN
v_id := seq_wire_id.NEXTVAL;
INSERT INTO bnk_wire (wire_id, acct_id, wire_typ, wire_dir, amt, orig_nm, orig_acct, orig_aba, memo, sts_cd, cre_dt, cre_usr)
VALUES (v_id, p_acct_id, 'DOM', 'IN', p_amt, p_orig_nm, p_orig_acct, p_orig_aba, p_memo, 'RECEIVED', SYSDATE, 'SYSTEM');
v_txn_id := seq_txn_id.NEXTVAL;
INSERT INTO bnk_txn (txn_id, acct_id, txn_typ, txn_amt, txn_dt, post_dt, eff_dt, ref_no, descr, sts_cd)
VALUES (v_txn_id, p_acct_id, 'WIRE_IN', p_amt, SYSDATE, SYSDATE, SYSDATE,
'W' || v_id, 'Wire from ' || p_orig_nm, 'POSTED');
pkg_acct.p_update_bal(p_acct_id, p_amt, 'WIRE');
pkg_gl.p_post_pair('2100', '1010', p_amt, 'Wire received ' || v_id, 'WIRE', v_id);
pkg_util.p_log_aud('BNK_WIRE', v_id, 'RECEIVE', 'Wire received: ' || p_amt || ' from ' || p_orig_nm);
END p_receive;

FUNCTION f_get(p_wire_id IN NUMBER) RETURN t_wire_rec IS
v_rec t_wire_rec;
BEGIN
SELECT wire_id, acct_id, wire_typ, wire_dir, amt, ben_nm, ben_acct, ben_aba, ben_bank,
orig_nm, orig_acct, orig_aba, memo, sts_cd, appr_usr, appr_dt, cre_dt
INTO v_rec.wire_id, v_rec.acct_id, v_rec.wire_typ, v_rec.wire_dir, v_rec.amt,
v_rec.ben_nm, v_rec.ben_acct, v_rec.ben_aba, v_rec.ben_bank,
v_rec.orig_nm, v_rec.orig_acct, v_rec.orig_aba, v_rec.memo,
v_rec.sts_cd, v_rec.appr_usr, v_rec.appr_dt, v_rec.cre_dt
FROM bnk_wire WHERE wire_id = p_wire_id;
RETURN v_rec;
EXCEPTION
WHEN NO_DATA_FOUND THEN raise_application_error(-20611, 'Wire not found: ' || p_wire_id);
END f_get;

FUNCTION f_search(p_acct_id IN NUMBER DEFAULT NULL, p_sts IN VARCHAR2 DEFAULT NULL, p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT wire_id, acct_id, wire_typ, wire_dir, amt, ben_nm, orig_nm, sts_cd, cre_dt
FROM bnk_wire
WHERE (p_acct_id IS NULL OR acct_id = p_acct_id)
AND (p_sts IS NULL OR sts_cd = p_sts)
AND (p_from_dt IS NULL OR cre_dt >= p_from_dt)
AND (p_to_dt IS NULL OR cre_dt <= p_to_dt)
ORDER BY cre_dt DESC;
RETURN v_rc;
END f_search;

PROCEDURE p_ofac_screen(p_wire_id IN NUMBER) IS
v_rec t_wire_rec;
v_hit NUMBER := 0;
BEGIN
v_rec := f_get(p_wire_id);
SELECT COUNT(*) INTO v_hit FROM bnk_lkp
WHERE lkp_typ = 'OFAC' AND is_active = 'Y'
AND (UPPER(v_rec.ben_nm) LIKE '%' || UPPER(lkp_cd) || '%'
OR UPPER(v_rec.orig_nm) LIKE '%' || UPPER(lkp_cd) || '%');
IF v_hit > 0 THEN
UPDATE bnk_wire SET sts_cd = 'OFAC_HOLD' WHERE wire_id = p_wire_id;
pkg_util.p_gen_alert('OFAC_HIT', 'CRITICAL', 'OFAC hit on wire ' || p_wire_id || ': ' || v_rec.ben_nm, 'WIRE', p_wire_id);
pkg_util.p_log_aud('BNK_WIRE', p_wire_id, 'OFAC', 'OFAC hit: ' || v_rec.ben_nm);
END IF;
END p_ofac_screen;

FUNCTION f_pending_approvals RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR SELECT wire_id, acct_id, amt, ben_nm, wire_typ, cre_dt, cre_usr
FROM bnk_wire WHERE sts_cd = 'PENDING' ORDER BY cre_dt;
RETURN v_rc;
END f_pending_approvals;

END pkg_wire;
/

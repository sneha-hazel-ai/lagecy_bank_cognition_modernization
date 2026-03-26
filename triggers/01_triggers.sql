CREATE OR REPLACE TRIGGER trg_cust_biu
BEFORE INSERT OR UPDATE ON bnk_cust FOR EACH ROW
BEGIN
IF INSERTING THEN
:NEW.cre_dt := NVL(:NEW.cre_dt, SYSDATE);
:NEW.cre_usr := NVL(:NEW.cre_usr, USER);
:NEW.sts_cd := NVL(:NEW.sts_cd, 'ACTIVE');
:NEW.risk_rtg := NVL(:NEW.risk_rtg, 'LOW');
END IF;
IF UPDATING THEN
:NEW.upd_dt := SYSDATE;
:NEW.upd_usr := NVL(:NEW.upd_usr, USER);
END IF;
:NEW.frst_nm := UPPER(:NEW.frst_nm);
:NEW.last_nm := UPPER(:NEW.last_nm);
:NEW.mid_nm := UPPER(:NEW.mid_nm);
:NEW.bus_nm := UPPER(:NEW.bus_nm);
IF :NEW.email IS NOT NULL THEN :NEW.email := LOWER(:NEW.email); END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_cust_aud
AFTER UPDATE ON bnk_cust FOR EACH ROW
BEGIN
IF :OLD.sts_cd != :NEW.sts_cd THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_CUST', :NEW.cust_id, 'STS_CHG', 'Status changed', :OLD.sts_cd, :NEW.sts_cd, USER, SYSDATE);
END IF;
IF NVL(:OLD.risk_rtg, 'X') != NVL(:NEW.risk_rtg, 'X') THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_CUST', :NEW.cust_id, 'RISK_CHG', 'Risk rating changed', :OLD.risk_rtg, :NEW.risk_rtg, USER, SYSDATE);
END IF;
IF NVL(:OLD.ssn_tin, 'X') != NVL(:NEW.ssn_tin, 'X') THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_CUST', :NEW.cust_id, 'SSN_CHG', 'SSN/TIN changed', 'XXX', 'XXX', USER, SYSDATE);
END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_acct_biu
BEFORE INSERT OR UPDATE ON bnk_acct FOR EACH ROW
BEGIN
IF INSERTING THEN
:NEW.cre_dt := NVL(:NEW.cre_dt, SYSDATE);
:NEW.cre_usr := NVL(:NEW.cre_usr, USER);
:NEW.sts_cd := NVL(:NEW.sts_cd, 'ACTIVE');
:NEW.open_dt := NVL(:NEW.open_dt, SYSDATE);
:NEW.cur_bal := NVL(:NEW.cur_bal, 0);
:NEW.avl_bal := NVL(:NEW.avl_bal, 0);
:NEW.hold_amt := NVL(:NEW.hold_amt, 0);
:NEW.int_accrued := NVL(:NEW.int_accrued, 0);
:NEW.ytd_int := NVL(:NEW.ytd_int, 0);
END IF;
IF UPDATING THEN
:NEW.upd_dt := SYSDATE;
END IF;
:NEW.avl_bal := GREATEST(:NEW.cur_bal - :NEW.hold_amt, -NVL(:NEW.od_limit, 0));
END;
/

CREATE OR REPLACE TRIGGER trg_acct_aud
AFTER UPDATE ON bnk_acct FOR EACH ROW
BEGIN
IF :OLD.sts_cd != :NEW.sts_cd THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_ACCT', :NEW.acct_id, 'STS_CHG', 'Account status changed', :OLD.sts_cd, :NEW.sts_cd, USER, SYSDATE);
END IF;
IF :OLD.cur_bal != :NEW.cur_bal THEN
IF :NEW.cur_bal < 0 AND :OLD.cur_bal >= 0 THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_ACCT', :NEW.acct_id, 'OD_EVENT', 'Account overdrawn', TO_CHAR(:OLD.cur_bal), TO_CHAR(:NEW.cur_bal), USER, SYSDATE);
END IF;
END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_txn_bi
BEFORE INSERT ON bnk_txn FOR EACH ROW
BEGIN
:NEW.cre_dt := NVL(:NEW.cre_dt, SYSDATE);
:NEW.txn_dt := NVL(:NEW.txn_dt, SYSDATE);
:NEW.sts_cd := NVL(:NEW.sts_cd, 'POSTED');
IF :NEW.sts_cd = 'POSTED' THEN
:NEW.post_dt := NVL(:NEW.post_dt, SYSDATE);
END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_loan_biu
BEFORE INSERT OR UPDATE ON bnk_loan FOR EACH ROW
BEGIN
IF INSERTING THEN
:NEW.cre_dt := NVL(:NEW.cre_dt, SYSDATE);
:NEW.cre_usr := NVL(:NEW.cre_usr, USER);
:NEW.sts_cd := NVL(:NEW.sts_cd, 'PENDING');
:NEW.dlq_days := NVL(:NEW.dlq_days, 0);
:NEW.dlq_amt := NVL(:NEW.dlq_amt, 0);
:NEW.int_accrued := NVL(:NEW.int_accrued, 0);
:NEW.ytd_int := NVL(:NEW.ytd_int, 0);
END IF;
IF UPDATING THEN
:NEW.upd_dt := SYSDATE;
END IF;
IF :NEW.cur_bal <= 0 AND :NEW.sts_cd = 'ACTIVE' THEN
:NEW.sts_cd := 'PAID_OFF';
:NEW.cur_bal := 0;
END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_loan_aud
AFTER UPDATE ON bnk_loan FOR EACH ROW
BEGIN
IF :OLD.sts_cd != :NEW.sts_cd THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_LOAN', :NEW.loan_id, 'STS_CHG', 'Loan status changed', :OLD.sts_cd, :NEW.sts_cd, USER, SYSDATE);
END IF;
IF :OLD.dlq_days < 30 AND :NEW.dlq_days >= 30 THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_LOAN', :NEW.loan_id, 'DLQ_30', 'Loan 30+ days delinquent', TO_CHAR(:OLD.dlq_days), TO_CHAR(:NEW.dlq_days), USER, SYSDATE);
END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_wire_biu
BEFORE INSERT OR UPDATE ON bnk_wire FOR EACH ROW
BEGIN
IF INSERTING THEN
:NEW.cre_dt := NVL(:NEW.cre_dt, SYSDATE);
:NEW.cre_usr := NVL(:NEW.cre_usr, USER);
:NEW.sts_cd := NVL(:NEW.sts_cd, 'PENDING');
END IF;
:NEW.ben_nm := UPPER(:NEW.ben_nm);
:NEW.orig_nm := UPPER(:NEW.orig_nm);
END;
/

CREATE OR REPLACE TRIGGER trg_wire_aud
AFTER INSERT OR UPDATE ON bnk_wire FOR EACH ROW
BEGIN
IF INSERTING AND :NEW.amt >= 10000 THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_WIRE', :NEW.wire_id, 'WIRE_LG', 'Large wire: ' || :NEW.amt, USER, SYSDATE);
END IF;
IF UPDATING AND :OLD.sts_cd != :NEW.sts_cd THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, old_val, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_WIRE', :NEW.wire_id, 'STS_CHG', 'Wire status changed', :OLD.sts_cd, :NEW.sts_cd, USER, SYSDATE);
END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_usr_biu
BEFORE INSERT OR UPDATE ON bnk_usr FOR EACH ROW
BEGIN
IF INSERTING THEN
:NEW.cre_dt := NVL(:NEW.cre_dt, SYSDATE);
:NEW.is_active := NVL(:NEW.is_active, 'Y');
:NEW.fail_cnt := NVL(:NEW.fail_cnt, 0);
END IF;
IF UPDATING THEN :NEW.upd_dt := SYSDATE; END IF;
:NEW.usr_id := UPPER(:NEW.usr_id);
END;
/

CREATE OR REPLACE TRIGGER trg_gl_txn_ai
AFTER INSERT ON bnk_gl_txn FOR EACH ROW
BEGIN
IF :NEW.dr_amt != :NEW.cr_amt AND :NEW.dr_amt > 0 AND :NEW.cr_amt > 0 THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_GL_TXN', :NEW.gl_txn_id, 'UNBAL', 'Unbalanced GL entry: DR=' || :NEW.dr_amt || ' CR=' || :NEW.cr_amt, USER, SYSDATE);
END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_fee_ai
AFTER INSERT ON bnk_fee_txn FOR EACH ROW
BEGIN
IF :NEW.fee_amt >= 100 THEN
INSERT INTO bnk_aud (aud_id, tbl_nm, rec_id, act_cd, act_desc, new_val, usr_id, aud_dt)
VALUES (seq_aud_id.NEXTVAL, 'BNK_FEE_TXN', :NEW.fee_id, 'LG_FEE', 'Large fee assessed: ' || :NEW.fee_typ, TO_CHAR(:NEW.fee_amt), USER, SYSDATE);
END IF;
END;
/

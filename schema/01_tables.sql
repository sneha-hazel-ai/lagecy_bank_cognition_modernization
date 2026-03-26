CREATE TABLE bnk_branch (
br_id NUMBER(6) NOT NULL,
br_nm VARCHAR2(100) NOT NULL,
br_cd VARCHAR2(10) NOT NULL,
addr_1 VARCHAR2(200),
addr_2 VARCHAR2(200),
city VARCHAR2(100),
st_cd VARCHAR2(2),
zip VARCHAR2(10),
ph VARCHAR2(20),
mgr_nm VARCHAR2(100),
sts_cd VARCHAR2(10) DEFAULT 'ACTIVE',
aba_no VARCHAR2(9),
cre_dt DATE DEFAULT SYSDATE,
upd_dt DATE,
CONSTRAINT pk_branch PRIMARY KEY (br_id),
CONSTRAINT uk_br_cd UNIQUE (br_cd)
);

CREATE TABLE bnk_cust (
cust_id NUMBER(10) NOT NULL,
cust_typ VARCHAR2(10) NOT NULL,
frst_nm VARCHAR2(50),
last_nm VARCHAR2(50),
mid_nm VARCHAR2(50),
bus_nm VARCHAR2(200),
ssn_tin VARCHAR2(11),
dob DATE,
addr_1 VARCHAR2(200),
addr_2 VARCHAR2(200),
city VARCHAR2(100),
st_cd VARCHAR2(2),
zip VARCHAR2(10),
ph_hm VARCHAR2(20),
ph_wk VARCHAR2(20),
ph_mb VARCHAR2(20),
email VARCHAR2(150),
dl_no VARCHAR2(30),
dl_st VARCHAR2(2),
risk_rtg VARCHAR2(10) DEFAULT 'LOW',
sts_cd VARCHAR2(10) DEFAULT 'ACTIVE',
kyc_dt DATE,
cip_sts VARCHAR2(10),
br_id NUMBER(6),
cre_dt DATE DEFAULT SYSDATE,
cre_usr VARCHAR2(30),
upd_dt DATE,
upd_usr VARCHAR2(30),
CONSTRAINT pk_cust PRIMARY KEY (cust_id),
CONSTRAINT fk_cust_br FOREIGN KEY (br_id) REFERENCES bnk_branch(br_id)
);

CREATE TABLE bnk_prod (
prod_id NUMBER(6) NOT NULL,
prod_cd VARCHAR2(20) NOT NULL,
prod_nm VARCHAR2(100) NOT NULL,
prod_typ VARCHAR2(20) NOT NULL,
int_rt NUMBER(7,4),
min_bal NUMBER(15,2) DEFAULT 0,
mnth_fee NUMBER(10,2) DEFAULT 0,
od_fee NUMBER(10,2) DEFAULT 35,
nsf_fee NUMBER(10,2) DEFAULT 35,
is_active VARCHAR2(1) DEFAULT 'Y',
cre_dt DATE DEFAULT SYSDATE,
CONSTRAINT pk_prod PRIMARY KEY (prod_id),
CONSTRAINT uk_prod_cd UNIQUE (prod_cd)
);

CREATE TABLE bnk_acct (
acct_id NUMBER(12) NOT NULL,
acct_no VARCHAR2(20) NOT NULL,
acct_typ VARCHAR2(20) NOT NULL,
cust_id NUMBER(10) NOT NULL,
prod_id NUMBER(6) NOT NULL,
br_id NUMBER(6) NOT NULL,
cur_bal NUMBER(15,2) DEFAULT 0,
avl_bal NUMBER(15,2) DEFAULT 0,
hold_amt NUMBER(15,2) DEFAULT 0,
int_rt NUMBER(7,4),
od_limit NUMBER(15,2) DEFAULT 0,
sts_cd VARCHAR2(10) DEFAULT 'ACTIVE',
open_dt DATE DEFAULT SYSDATE,
close_dt DATE,
last_txn_dt DATE,
last_stmt_dt DATE,
int_accrued NUMBER(15,2) DEFAULT 0,
ytd_int NUMBER(15,2) DEFAULT 0,
cre_dt DATE DEFAULT SYSDATE,
cre_usr VARCHAR2(30),
upd_dt DATE,
upd_usr VARCHAR2(30),
CONSTRAINT pk_acct PRIMARY KEY (acct_id),
CONSTRAINT uk_acct_no UNIQUE (acct_no),
CONSTRAINT fk_acct_cust FOREIGN KEY (cust_id) REFERENCES bnk_cust(cust_id),
CONSTRAINT fk_acct_prod FOREIGN KEY (prod_id) REFERENCES bnk_prod(prod_id),
CONSTRAINT fk_acct_br FOREIGN KEY (br_id) REFERENCES bnk_branch(br_id)
);

CREATE TABLE bnk_acct_hold (
hold_id NUMBER(10) NOT NULL,
acct_id NUMBER(12) NOT NULL,
hold_typ VARCHAR2(20),
hold_amt NUMBER(15,2) NOT NULL,
eff_dt DATE DEFAULT SYSDATE,
exp_dt DATE,
sts_cd VARCHAR2(10) DEFAULT 'ACTIVE',
reason VARCHAR2(200),
cre_dt DATE DEFAULT SYSDATE,
cre_usr VARCHAR2(30),
CONSTRAINT pk_acct_hold PRIMARY KEY (hold_id),
CONSTRAINT fk_hold_acct FOREIGN KEY (acct_id) REFERENCES bnk_acct(acct_id)
);

CREATE TABLE bnk_txn (
txn_id NUMBER(15) NOT NULL,
acct_id NUMBER(12) NOT NULL,
txn_typ VARCHAR2(20) NOT NULL,
txn_amt NUMBER(15,2) NOT NULL,
txn_dt DATE DEFAULT SYSDATE,
post_dt DATE,
eff_dt DATE,
ref_no VARCHAR2(30),
descr VARCHAR2(200),
sts_cd VARCHAR2(10) DEFAULT 'POSTED',
br_id NUMBER(6),
usr_id VARCHAR2(30),
batch_id NUMBER(10),
cre_dt DATE DEFAULT SYSDATE,
CONSTRAINT pk_txn PRIMARY KEY (txn_id),
CONSTRAINT fk_txn_acct FOREIGN KEY (acct_id) REFERENCES bnk_acct(acct_id)
);

CREATE TABLE bnk_loan (
loan_id NUMBER(10) NOT NULL,
loan_no VARCHAR2(20) NOT NULL,
cust_id NUMBER(10) NOT NULL,
acct_id NUMBER(12),
loan_typ VARCHAR2(20) NOT NULL,
orig_amt NUMBER(15,2) NOT NULL,
cur_bal NUMBER(15,2),
int_rt NUMBER(7,4) NOT NULL,
term_mths NUMBER(5),
pmt_amt NUMBER(15,2),
pmt_freq VARCHAR2(10) DEFAULT 'MONTHLY',
orig_dt DATE,
mat_dt DATE,
next_pmt_dt DATE,
last_pmt_dt DATE,
last_pmt_amt NUMBER(15,2),
dlq_days NUMBER(5) DEFAULT 0,
dlq_amt NUMBER(15,2) DEFAULT 0,
sts_cd VARCHAR2(10) DEFAULT 'PENDING',
coll_desc VARCHAR2(500),
coll_val NUMBER(15,2),
int_accrued NUMBER(15,2) DEFAULT 0,
ytd_int NUMBER(15,2) DEFAULT 0,
br_id NUMBER(6),
cre_dt DATE DEFAULT SYSDATE,
cre_usr VARCHAR2(30),
upd_dt DATE,
upd_usr VARCHAR2(30),
CONSTRAINT pk_loan PRIMARY KEY (loan_id),
CONSTRAINT uk_loan_no UNIQUE (loan_no),
CONSTRAINT fk_loan_cust FOREIGN KEY (cust_id) REFERENCES bnk_cust(cust_id)
);

CREATE TABLE bnk_ln_pmt (
pmt_id NUMBER(12) NOT NULL,
loan_id NUMBER(10) NOT NULL,
pmt_dt DATE DEFAULT SYSDATE,
pmt_amt NUMBER(15,2) NOT NULL,
prin_amt NUMBER(15,2),
int_amt NUMBER(15,2),
fee_amt NUMBER(15,2) DEFAULT 0,
late_fee NUMBER(15,2) DEFAULT 0,
sts_cd VARCHAR2(10) DEFAULT 'POSTED',
ref_no VARCHAR2(30),
cre_dt DATE DEFAULT SYSDATE,
cre_usr VARCHAR2(30),
CONSTRAINT pk_ln_pmt PRIMARY KEY (pmt_id),
CONSTRAINT fk_lnpmt_loan FOREIGN KEY (loan_id) REFERENCES bnk_loan(loan_id)
);

CREATE TABLE bnk_gl (
gl_id NUMBER(10) NOT NULL,
gl_acct VARCHAR2(20) NOT NULL,
gl_nm VARCHAR2(100) NOT NULL,
gl_typ VARCHAR2(20) NOT NULL,
gl_cat VARCHAR2(20),
cur_bal NUMBER(15,2) DEFAULT 0,
is_active VARCHAR2(1) DEFAULT 'Y',
cre_dt DATE DEFAULT SYSDATE,
CONSTRAINT pk_gl PRIMARY KEY (gl_id),
CONSTRAINT uk_gl_acct UNIQUE (gl_acct)
);

CREATE TABLE bnk_gl_txn (
gl_txn_id NUMBER(15) NOT NULL,
gl_id NUMBER(10) NOT NULL,
txn_dt DATE DEFAULT SYSDATE,
dr_amt NUMBER(15,2) DEFAULT 0,
cr_amt NUMBER(15,2) DEFAULT 0,
descr VARCHAR2(200),
ref_typ VARCHAR2(20),
ref_id NUMBER(15),
cre_dt DATE DEFAULT SYSDATE,
cre_usr VARCHAR2(30),
CONSTRAINT pk_gl_txn PRIMARY KEY (gl_txn_id),
CONSTRAINT fk_gltxn_gl FOREIGN KEY (gl_id) REFERENCES bnk_gl(gl_id)
);

CREATE TABLE bnk_wire (
wire_id NUMBER(10) NOT NULL,
acct_id NUMBER(12) NOT NULL,
wire_typ VARCHAR2(10) NOT NULL,
wire_dir VARCHAR2(3) NOT NULL,
amt NUMBER(15,2) NOT NULL,
ben_nm VARCHAR2(200),
ben_acct VARCHAR2(30),
ben_aba VARCHAR2(9),
ben_bank VARCHAR2(200),
orig_nm VARCHAR2(200),
orig_acct VARCHAR2(30),
orig_aba VARCHAR2(9),
memo VARCHAR2(500),
sts_cd VARCHAR2(20) DEFAULT 'PENDING',
appr_usr VARCHAR2(30),
appr_dt DATE,
cre_dt DATE DEFAULT SYSDATE,
cre_usr VARCHAR2(30),
CONSTRAINT pk_wire PRIMARY KEY (wire_id),
CONSTRAINT fk_wire_acct FOREIGN KEY (acct_id) REFERENCES bnk_acct(acct_id)
);

CREATE TABLE bnk_usr (
usr_id VARCHAR2(30) NOT NULL,
usr_nm VARCHAR2(100) NOT NULL,
pwd_hash VARCHAR2(200),
role_cd VARCHAR2(20),
br_id NUMBER(6),
is_active VARCHAR2(1) DEFAULT 'Y',
last_login DATE,
fail_cnt NUMBER(3) DEFAULT 0,
lock_dt DATE,
pwd_exp_dt DATE,
cre_dt DATE DEFAULT SYSDATE,
upd_dt DATE,
CONSTRAINT pk_usr PRIMARY KEY (usr_id)
);

CREATE TABLE bnk_aud (
aud_id NUMBER(15) NOT NULL,
tbl_nm VARCHAR2(30),
rec_id NUMBER(15),
act_cd VARCHAR2(20),
act_desc VARCHAR2(2000),
old_val VARCHAR2(2000),
new_val VARCHAR2(2000),
usr_id VARCHAR2(30),
aud_dt DATE DEFAULT SYSDATE,
CONSTRAINT pk_aud PRIMARY KEY (aud_id)
);

CREATE TABLE bnk_fee_txn (
fee_id NUMBER(12) NOT NULL,
acct_id NUMBER(12) NOT NULL,
fee_typ VARCHAR2(20) NOT NULL,
fee_amt NUMBER(10,2) NOT NULL,
fee_dt DATE DEFAULT SYSDATE,
waived VARCHAR2(1) DEFAULT 'N',
ref_id NUMBER(15),
cre_dt DATE DEFAULT SYSDATE,
CONSTRAINT pk_fee_txn PRIMARY KEY (fee_id),
CONSTRAINT fk_fee_acct FOREIGN KEY (acct_id) REFERENCES bnk_acct(acct_id)
);

CREATE TABLE bnk_cd (
cd_id NUMBER(10) NOT NULL,
acct_id NUMBER(12) NOT NULL,
prin_amt NUMBER(15,2) NOT NULL,
int_rt NUMBER(7,4) NOT NULL,
term_mths NUMBER(4) NOT NULL,
mat_dt DATE NOT NULL,
renew_typ VARCHAR2(10) DEFAULT 'AUTO',
penalty_rt NUMBER(7,4),
sts_cd VARCHAR2(10) DEFAULT 'ACTIVE',
cre_dt DATE DEFAULT SYSDATE,
CONSTRAINT pk_cd PRIMARY KEY (cd_id),
CONSTRAINT fk_cd_acct FOREIGN KEY (acct_id) REFERENCES bnk_acct(acct_id)
);

CREATE TABLE bnk_stop_pmt (
stop_id NUMBER(10) NOT NULL,
acct_id NUMBER(12) NOT NULL,
chk_no_from VARCHAR2(10),
chk_no_to VARCHAR2(10),
payee VARCHAR2(200),
amt NUMBER(15,2),
eff_dt DATE DEFAULT SYSDATE,
exp_dt DATE,
sts_cd VARCHAR2(10) DEFAULT 'ACTIVE',
fee_amt NUMBER(10,2) DEFAULT 30,
cre_dt DATE DEFAULT SYSDATE,
cre_usr VARCHAR2(30),
CONSTRAINT pk_stop_pmt PRIMARY KEY (stop_id),
CONSTRAINT fk_stop_acct FOREIGN KEY (acct_id) REFERENCES bnk_acct(acct_id)
);

CREATE TABLE bnk_alert (
alert_id NUMBER(12) NOT NULL,
alert_typ VARCHAR2(30),
alert_lvl VARCHAR2(20),
alert_msg VARCHAR2(4000),
ref_typ VARCHAR2(20),
ref_id NUMBER(15),
cre_dt DATE DEFAULT SYSDATE,
sts_cd VARCHAR2(20) DEFAULT 'NEW',
CONSTRAINT pk_alert PRIMARY KEY (alert_id)
);

CREATE TABLE bnk_lkp (
lkp_typ VARCHAR2(30) NOT NULL,
lkp_cd VARCHAR2(50) NOT NULL,
lkp_val VARCHAR2(500),
lkp_desc VARCHAR2(200),
is_active VARCHAR2(1) DEFAULT 'Y',
cre_dt DATE DEFAULT SYSDATE,
upd_dt DATE,
CONSTRAINT pk_lkp PRIMARY KEY (lkp_typ, lkp_cd)
);

CREATE TABLE bnk_eod_log (
log_id NUMBER(10) NOT NULL,
bus_dt DATE,
strt_dt DATE,
end_dt DATE,
sts_cd VARCHAR2(20),
log_typ VARCHAR2(20),
tot_jobs NUMBER(5),
fail_jobs NUMBER(5),
err_msg VARCHAR2(2000),
CONSTRAINT pk_eod_log PRIMARY KEY (log_id)
);

CREATE SEQUENCE seq_cust_id START WITH 100001 INCREMENT BY 1;
CREATE SEQUENCE seq_acct_id START WITH 200001 INCREMENT BY 1;
CREATE SEQUENCE seq_txn_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_loan_id START WITH 300001 INCREMENT BY 1;
CREATE SEQUENCE seq_pmt_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_gl_txn_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_wire_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_aud_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_hold_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_fee_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_cd_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_stop_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_alert_id START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_eod_id START WITH 1 INCREMENT BY 1;

CREATE INDEX idx_cust_ssn ON bnk_cust(ssn_tin);
CREATE INDEX idx_cust_nm ON bnk_cust(last_nm, frst_nm);
CREATE INDEX idx_cust_br ON bnk_cust(br_id);
CREATE INDEX idx_acct_cust ON bnk_acct(cust_id);
CREATE INDEX idx_acct_typ ON bnk_acct(acct_typ);
CREATE INDEX idx_acct_br ON bnk_acct(br_id);
CREATE INDEX idx_txn_acct ON bnk_txn(acct_id);
CREATE INDEX idx_txn_dt ON bnk_txn(txn_dt);
CREATE INDEX idx_txn_ref ON bnk_txn(ref_no);
CREATE INDEX idx_loan_cust ON bnk_loan(cust_id);
CREATE INDEX idx_loan_sts ON bnk_loan(sts_cd);
CREATE INDEX idx_lnpmt_loan ON bnk_ln_pmt(loan_id);
CREATE INDEX idx_gl_txn_dt ON bnk_gl_txn(txn_dt);
CREATE INDEX idx_wire_acct ON bnk_wire(acct_id);
CREATE INDEX idx_wire_sts ON bnk_wire(sts_cd);
CREATE INDEX idx_aud_tbl ON bnk_aud(tbl_nm, rec_id);
CREATE INDEX idx_aud_dt ON bnk_aud(aud_dt);
CREATE INDEX idx_fee_acct ON bnk_fee_txn(acct_id);
CREATE INDEX idx_hold_acct ON bnk_acct_hold(acct_id);
CREATE INDEX idx_alert_typ ON bnk_alert(alert_typ);
CREATE INDEX idx_stop_acct ON bnk_stop_pmt(acct_id);

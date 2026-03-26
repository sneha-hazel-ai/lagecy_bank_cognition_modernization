CREATE OR REPLACE PACKAGE pkg_rpt AS
FUNCTION f_daily_summary RETURN SYS_REFCURSOR;
FUNCTION f_branch_summary(p_br_id IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
FUNCTION f_deposit_summary RETURN SYS_REFCURSOR;
FUNCTION f_loan_portfolio RETURN SYS_REFCURSOR;
FUNCTION f_delinquency_rpt RETURN SYS_REFCURSOR;
FUNCTION f_large_txn_rpt(p_threshold IN NUMBER DEFAULT 10000, p_days IN NUMBER DEFAULT 1) RETURN SYS_REFCURSOR;
FUNCTION f_new_acct_rpt(p_days IN NUMBER DEFAULT 30) RETURN SYS_REFCURSOR;
FUNCTION f_closed_acct_rpt(p_days IN NUMBER DEFAULT 30) RETURN SYS_REFCURSOR;
FUNCTION f_overdraft_rpt RETURN SYS_REFCURSOR;
FUNCTION f_fee_income_rpt(p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR;
FUNCTION f_wire_activity(p_days IN NUMBER DEFAULT 7) RETURN SYS_REFCURSOR;
FUNCTION f_dormant_acct_rpt RETURN SYS_REFCURSOR;
FUNCTION f_ctr_rpt(p_from_dt IN DATE, p_to_dt IN DATE) RETURN SYS_REFCURSOR;
FUNCTION f_user_activity(p_usr IN VARCHAR2 DEFAULT NULL, p_days IN NUMBER DEFAULT 1) RETURN SYS_REFCURSOR;
FUNCTION f_eod_status RETURN SYS_REFCURSOR;
FUNCTION f_alert_summary RETURN SYS_REFCURSOR;
FUNCTION f_customer_profile(p_cust_id IN NUMBER) RETURN SYS_REFCURSOR;
PROCEDURE p_gen_1099_int(p_year IN NUMBER);
END pkg_rpt;
/

CREATE OR REPLACE PACKAGE BODY pkg_rpt AS

FUNCTION f_daily_summary RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT 'Total Deposits' AS metric,
(SELECT COUNT(*) FROM bnk_acct WHERE sts_cd = 'ACTIVE' AND acct_typ IN ('DDA','SAV','MMA','CD')) AS cnt,
(SELECT NVL(SUM(cur_bal), 0) FROM bnk_acct WHERE sts_cd = 'ACTIVE' AND acct_typ IN ('DDA','SAV','MMA','CD')) AS amt
FROM DUAL
UNION ALL
SELECT 'Total Loans',
(SELECT COUNT(*) FROM bnk_loan WHERE sts_cd IN ('ACTIVE','DELINQUENT')),
(SELECT NVL(SUM(cur_bal), 0) FROM bnk_loan WHERE sts_cd IN ('ACTIVE','DELINQUENT'))
FROM DUAL
UNION ALL
SELECT 'Today Transactions',
(SELECT COUNT(*) FROM bnk_txn WHERE TRUNC(txn_dt) = TRUNC(SYSDATE) AND sts_cd = 'POSTED'),
(SELECT NVL(SUM(ABS(txn_amt)), 0) FROM bnk_txn WHERE TRUNC(txn_dt) = TRUNC(SYSDATE) AND sts_cd = 'POSTED')
FROM DUAL
UNION ALL
SELECT 'Today Deposits',
(SELECT COUNT(*) FROM bnk_txn WHERE TRUNC(txn_dt) = TRUNC(SYSDATE) AND txn_amt > 0 AND sts_cd = 'POSTED'),
(SELECT NVL(SUM(txn_amt), 0) FROM bnk_txn WHERE TRUNC(txn_dt) = TRUNC(SYSDATE) AND txn_amt > 0 AND sts_cd = 'POSTED')
FROM DUAL
UNION ALL
SELECT 'Today Withdrawals',
(SELECT COUNT(*) FROM bnk_txn WHERE TRUNC(txn_dt) = TRUNC(SYSDATE) AND txn_amt < 0 AND sts_cd = 'POSTED'),
(SELECT NVL(SUM(ABS(txn_amt)), 0) FROM bnk_txn WHERE TRUNC(txn_dt) = TRUNC(SYSDATE) AND txn_amt < 0 AND sts_cd = 'POSTED')
FROM DUAL
UNION ALL
SELECT 'Pending Wires',
(SELECT COUNT(*) FROM bnk_wire WHERE sts_cd = 'PENDING'),
(SELECT NVL(SUM(amt), 0) FROM bnk_wire WHERE sts_cd = 'PENDING')
FROM DUAL
UNION ALL
SELECT 'Open Alerts',
(SELECT COUNT(*) FROM bnk_alert WHERE sts_cd = 'NEW'),
0 FROM DUAL;
RETURN v_rc;
END f_daily_summary;

FUNCTION f_branch_summary(p_br_id IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT b.br_id, b.br_nm, b.br_cd,
(SELECT COUNT(*) FROM bnk_acct WHERE br_id = b.br_id AND sts_cd = 'ACTIVE') AS acct_cnt,
(SELECT NVL(SUM(cur_bal), 0) FROM bnk_acct WHERE br_id = b.br_id AND sts_cd = 'ACTIVE') AS dep_bal,
(SELECT COUNT(*) FROM bnk_loan WHERE br_id = b.br_id AND sts_cd IN ('ACTIVE','DELINQUENT')) AS loan_cnt,
(SELECT NVL(SUM(cur_bal), 0) FROM bnk_loan WHERE br_id = b.br_id AND sts_cd IN ('ACTIVE','DELINQUENT')) AS loan_bal,
(SELECT COUNT(*) FROM bnk_cust WHERE br_id = b.br_id AND sts_cd = 'ACTIVE') AS cust_cnt
FROM bnk_branch b
WHERE b.sts_cd = 'ACTIVE' AND (p_br_id IS NULL OR b.br_id = p_br_id)
ORDER BY b.br_nm;
RETURN v_rc;
END f_branch_summary;

FUNCTION f_deposit_summary RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT acct_typ, COUNT(*) AS acct_cnt, NVL(SUM(cur_bal), 0) AS total_bal,
NVL(AVG(cur_bal), 0) AS avg_bal, NVL(MIN(cur_bal), 0) AS min_bal, NVL(MAX(cur_bal), 0) AS max_bal,
SUM(CASE WHEN cur_bal < 0 THEN 1 ELSE 0 END) AS neg_cnt,
SUM(CASE WHEN sts_cd = 'DORMANT' THEN 1 ELSE 0 END) AS dormant_cnt
FROM bnk_acct WHERE sts_cd IN ('ACTIVE','DORMANT') AND acct_typ IN ('DDA','SAV','MMA','CD')
GROUP BY acct_typ ORDER BY acct_typ;
RETURN v_rc;
END f_deposit_summary;

FUNCTION f_loan_portfolio RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT loan_typ, sts_cd, COUNT(*) AS loan_cnt, NVL(SUM(orig_amt), 0) AS total_orig,
NVL(SUM(cur_bal), 0) AS total_bal, NVL(AVG(int_rt), 0) AS avg_rt,
NVL(AVG(dlq_days), 0) AS avg_dlq,
SUM(CASE WHEN dlq_days > 30 THEN 1 ELSE 0 END) AS dlq_30,
SUM(CASE WHEN dlq_days > 60 THEN 1 ELSE 0 END) AS dlq_60,
SUM(CASE WHEN dlq_days > 90 THEN 1 ELSE 0 END) AS dlq_90
FROM bnk_loan WHERE sts_cd IN ('ACTIVE','DELINQUENT')
GROUP BY loan_typ, sts_cd ORDER BY loan_typ, sts_cd;
RETURN v_rc;
END f_loan_portfolio;

FUNCTION f_delinquency_rpt RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT l.loan_id, l.loan_no, l.cust_id,
(SELECT CASE WHEN c.cust_typ='IND' THEN c.last_nm||', '||c.frst_nm ELSE c.bus_nm END FROM bnk_cust c WHERE c.cust_id = l.cust_id) AS cust_nm,
l.loan_typ, l.orig_amt, l.cur_bal, l.pmt_amt, l.int_rt, l.dlq_days, l.dlq_amt,
l.next_pmt_dt, l.last_pmt_dt, l.last_pmt_amt,
CASE WHEN l.dlq_days >= 90 THEN 'Substandard'
WHEN l.dlq_days >= 60 THEN 'Special Mention'
WHEN l.dlq_days >= 30 THEN 'Watch' ELSE 'Current' END AS classification
FROM bnk_loan l WHERE l.sts_cd = 'DELINQUENT' AND l.dlq_days > 0
ORDER BY l.dlq_days DESC, l.cur_bal DESC;
RETURN v_rc;
END f_delinquency_rpt;

FUNCTION f_large_txn_rpt(p_threshold IN NUMBER DEFAULT 10000, p_days IN NUMBER DEFAULT 1) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT t.txn_id, t.acct_id, a.acct_no, a.cust_id,
(SELECT CASE WHEN c.cust_typ='IND' THEN c.last_nm||', '||c.frst_nm ELSE c.bus_nm END FROM bnk_cust c WHERE c.cust_id = a.cust_id) AS cust_nm,
t.txn_typ, t.txn_amt, t.txn_dt, t.descr, t.usr_id
FROM bnk_txn t JOIN bnk_acct a ON a.acct_id = t.acct_id
WHERE ABS(t.txn_amt) >= p_threshold AND t.txn_dt >= SYSDATE - p_days AND t.sts_cd = 'POSTED'
ORDER BY ABS(t.txn_amt) DESC;
RETURN v_rc;
END f_large_txn_rpt;

FUNCTION f_new_acct_rpt(p_days IN NUMBER DEFAULT 30) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT a.acct_id, a.acct_no, a.acct_typ, a.cust_id,
(SELECT CASE WHEN c.cust_typ='IND' THEN c.last_nm||', '||c.frst_nm ELSE c.bus_nm END FROM bnk_cust c WHERE c.cust_id = a.cust_id) AS cust_nm,
a.cur_bal, a.open_dt, a.br_id, a.cre_usr
FROM bnk_acct a WHERE a.open_dt >= SYSDATE - p_days ORDER BY a.open_dt DESC;
RETURN v_rc;
END f_new_acct_rpt;

FUNCTION f_closed_acct_rpt(p_days IN NUMBER DEFAULT 30) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT a.acct_id, a.acct_no, a.acct_typ, a.cust_id,
(SELECT CASE WHEN c.cust_typ='IND' THEN c.last_nm||', '||c.frst_nm ELSE c.bus_nm END FROM bnk_cust c WHERE c.cust_id = a.cust_id) AS cust_nm,
a.close_dt, a.br_id
FROM bnk_acct a WHERE a.sts_cd = 'CLOSED' AND a.close_dt >= SYSDATE - p_days ORDER BY a.close_dt DESC;
RETURN v_rc;
END f_closed_acct_rpt;

FUNCTION f_overdraft_rpt RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT a.acct_id, a.acct_no, a.cust_id,
(SELECT CASE WHEN c.cust_typ='IND' THEN c.last_nm||', '||c.frst_nm ELSE c.bus_nm END FROM bnk_cust c WHERE c.cust_id = a.cust_id) AS cust_nm,
a.cur_bal, a.od_limit, ABS(a.cur_bal) AS od_amt,
(SELECT COUNT(*) FROM bnk_fee_txn f WHERE f.acct_id = a.acct_id AND f.fee_typ = 'OD_FEE' AND f.fee_dt > SYSDATE - 30) AS od_cnt_30d,
(SELECT NVL(SUM(f.fee_amt), 0) FROM bnk_fee_txn f WHERE f.acct_id = a.acct_id AND f.fee_typ = 'OD_FEE' AND f.fee_dt > SYSDATE - 30) AS od_fees_30d
FROM bnk_acct a WHERE a.cur_bal < 0 AND a.sts_cd = 'ACTIVE' ORDER BY a.cur_bal;
RETURN v_rc;
END f_overdraft_rpt;

FUNCTION f_fee_income_rpt(p_from_dt IN DATE DEFAULT NULL, p_to_dt IN DATE DEFAULT NULL) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
v_from DATE := NVL(p_from_dt, TRUNC(SYSDATE, 'MM'));
v_to DATE := NVL(p_to_dt, SYSDATE);
BEGIN
OPEN v_rc FOR
SELECT fee_typ, COUNT(*) AS fee_cnt, NVL(SUM(fee_amt), 0) AS total_fees,
SUM(CASE WHEN waived = 'Y' THEN fee_amt ELSE 0 END) AS waived_amt,
SUM(CASE WHEN waived = 'N' THEN fee_amt ELSE 0 END) AS collected_amt
FROM bnk_fee_txn WHERE fee_dt BETWEEN v_from AND v_to
GROUP BY fee_typ ORDER BY total_fees DESC;
RETURN v_rc;
END f_fee_income_rpt;

FUNCTION f_wire_activity(p_days IN NUMBER DEFAULT 7) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT wire_dir, wire_typ, sts_cd, COUNT(*) AS wire_cnt, NVL(SUM(amt), 0) AS total_amt, NVL(AVG(amt), 0) AS avg_amt
FROM bnk_wire WHERE cre_dt >= SYSDATE - p_days
GROUP BY wire_dir, wire_typ, sts_cd ORDER BY wire_dir, wire_typ, sts_cd;
RETURN v_rc;
END f_wire_activity;

FUNCTION f_dormant_acct_rpt RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT a.acct_id, a.acct_no, a.acct_typ, a.cust_id,
(SELECT CASE WHEN c.cust_typ='IND' THEN c.last_nm||', '||c.frst_nm ELSE c.bus_nm END FROM bnk_cust c WHERE c.cust_id = a.cust_id) AS cust_nm,
a.cur_bal, a.last_txn_dt, ROUND(SYSDATE - a.last_txn_dt) AS days_inactive
FROM bnk_acct a WHERE a.sts_cd = 'DORMANT' ORDER BY a.last_txn_dt;
RETURN v_rc;
END f_dormant_acct_rpt;

FUNCTION f_ctr_rpt(p_from_dt IN DATE, p_to_dt IN DATE) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT alert_id, alert_msg, cre_dt, sts_cd
FROM bnk_alert WHERE alert_typ = 'CTR' AND cre_dt BETWEEN p_from_dt AND p_to_dt
ORDER BY cre_dt DESC;
RETURN v_rc;
END f_ctr_rpt;

FUNCTION f_user_activity(p_usr IN VARCHAR2 DEFAULT NULL, p_days IN NUMBER DEFAULT 1) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT usr_id, act_cd, COUNT(*) AS act_cnt FROM bnk_aud
WHERE aud_dt >= SYSDATE - p_days AND (p_usr IS NULL OR usr_id = UPPER(p_usr))
GROUP BY usr_id, act_cd ORDER BY usr_id, act_cnt DESC;
RETURN v_rc;
END f_user_activity;

FUNCTION f_eod_status RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT log_id, bus_dt, strt_dt, end_dt, sts_cd, log_typ, tot_jobs, fail_jobs,
ROUND((end_dt - strt_dt) * 86400) AS dur_secs, err_msg
FROM bnk_eod_log ORDER BY strt_dt DESC FETCH FIRST 20 ROWS ONLY;
RETURN v_rc;
END f_eod_status;

FUNCTION f_alert_summary RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT alert_typ, alert_lvl, sts_cd, COUNT(*) AS alert_cnt,
MIN(cre_dt) AS oldest, MAX(cre_dt) AS newest
FROM bnk_alert WHERE cre_dt > SYSDATE - 30
GROUP BY alert_typ, alert_lvl, sts_cd
ORDER BY DECODE(alert_lvl, 'CRITICAL', 1, 'HIGH', 2, 'MEDIUM', 3, 4), alert_cnt DESC;
RETURN v_rc;
END f_alert_summary;

FUNCTION f_customer_profile(p_cust_id IN NUMBER) RETURN SYS_REFCURSOR IS
v_rc SYS_REFCURSOR;
BEGIN
OPEN v_rc FOR
SELECT 'DEPOSITS' AS category,
(SELECT COUNT(*) FROM bnk_acct WHERE cust_id = p_cust_id AND sts_cd = 'ACTIVE' AND acct_typ IN ('DDA','SAV','MMA','CD')) AS cnt,
(SELECT NVL(SUM(cur_bal), 0) FROM bnk_acct WHERE cust_id = p_cust_id AND sts_cd = 'ACTIVE' AND acct_typ IN ('DDA','SAV','MMA','CD')) AS bal
FROM DUAL
UNION ALL
SELECT 'LOANS',
(SELECT COUNT(*) FROM bnk_loan WHERE cust_id = p_cust_id AND sts_cd IN ('ACTIVE','DELINQUENT')),
(SELECT NVL(SUM(cur_bal), 0) FROM bnk_loan WHERE cust_id = p_cust_id AND sts_cd IN ('ACTIVE','DELINQUENT'))
FROM DUAL
UNION ALL
SELECT 'WIRES',
(SELECT COUNT(*) FROM bnk_wire w JOIN bnk_acct a ON a.acct_id = w.acct_id WHERE a.cust_id = p_cust_id AND w.cre_dt > SYSDATE - 90),
(SELECT NVL(SUM(w.amt), 0) FROM bnk_wire w JOIN bnk_acct a ON a.acct_id = w.acct_id WHERE a.cust_id = p_cust_id AND w.cre_dt > SYSDATE - 90)
FROM DUAL
UNION ALL
SELECT 'FEES_YTD',
(SELECT COUNT(*) FROM bnk_fee_txn f JOIN bnk_acct a ON a.acct_id = f.acct_id WHERE a.cust_id = p_cust_id AND f.fee_dt >= TRUNC(SYSDATE, 'YYYY')),
(SELECT NVL(SUM(f.fee_amt), 0) FROM bnk_fee_txn f JOIN bnk_acct a ON a.acct_id = f.acct_id WHERE a.cust_id = p_cust_id AND f.fee_dt >= TRUNC(SYSDATE, 'YYYY'))
FROM DUAL
UNION ALL
SELECT 'ALERTS',
(SELECT COUNT(*) FROM bnk_alert WHERE alert_msg LIKE '%CUST:' || p_cust_id || '%' AND cre_dt > SYSDATE - 365),
0 FROM DUAL;
RETURN v_rc;
END f_customer_profile;

PROCEDURE p_gen_1099_int(p_year IN NUMBER) IS
CURSOR c_accts IS
SELECT a.cust_id, a.acct_id, a.acct_no, a.ytd_int,
(SELECT ssn_tin FROM bnk_cust WHERE cust_id = a.cust_id) AS ssn,
(SELECT CASE WHEN cust_typ='IND' THEN frst_nm || ' ' || last_nm ELSE bus_nm END FROM bnk_cust WHERE cust_id = a.cust_id) AS cust_nm
FROM bnk_acct a WHERE a.ytd_int > 10 AND EXTRACT(YEAR FROM a.open_dt) <= p_year;
v_cnt NUMBER := 0;
BEGIN
FOR r IN c_accts LOOP
pkg_util.p_log_aud('BNK_ACCT', r.acct_id, '1099_INT',
'1099-INT: ' || r.cust_nm || ' SSN=' || pkg_util.f_mask_ssn(r.ssn) || ' INT=' || r.ytd_int);
v_cnt := v_cnt + 1;
END LOOP;
pkg_util.p_log_aud('BNK_RPT', NULL, '1099_BATCH', '1099-INT generated for ' || v_cnt || ' accounts, year=' || p_year);
END p_gen_1099_int;

END pkg_rpt;
/

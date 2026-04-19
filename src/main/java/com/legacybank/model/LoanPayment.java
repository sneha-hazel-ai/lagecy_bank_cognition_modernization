package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "loan_payments")
public class LoanPayment {

    @Id
    private Long pmtId;

    @Indexed
    private Long loanId;

    private LocalDateTime pmtDt = LocalDateTime.now();
    private BigDecimal pmtAmt;
    private BigDecimal prinAmt;
    private BigDecimal intAmt;
    private BigDecimal feeAmt = BigDecimal.ZERO;
    private BigDecimal lateFee = BigDecimal.ZERO;
    private String stsCd = "POSTED";
    private String refNo;
    private LocalDateTime creDt = LocalDateTime.now();
    private String creUsr;

    public Long getPmtId() { return pmtId; }
    public void setPmtId(Long pmtId) { this.pmtId = pmtId; }
    public Long getLoanId() { return loanId; }
    public void setLoanId(Long loanId) { this.loanId = loanId; }
    public LocalDateTime getPmtDt() { return pmtDt; }
    public void setPmtDt(LocalDateTime pmtDt) { this.pmtDt = pmtDt; }
    public BigDecimal getPmtAmt() { return pmtAmt; }
    public void setPmtAmt(BigDecimal pmtAmt) { this.pmtAmt = pmtAmt; }
    public BigDecimal getPrinAmt() { return prinAmt; }
    public void setPrinAmt(BigDecimal prinAmt) { this.prinAmt = prinAmt; }
    public BigDecimal getIntAmt() { return intAmt; }
    public void setIntAmt(BigDecimal intAmt) { this.intAmt = intAmt; }
    public BigDecimal getFeeAmt() { return feeAmt; }
    public void setFeeAmt(BigDecimal feeAmt) { this.feeAmt = feeAmt; }
    public BigDecimal getLateFee() { return lateFee; }
    public void setLateFee(BigDecimal lateFee) { this.lateFee = lateFee; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public String getRefNo() { return refNo; }
    public void setRefNo(String refNo) { this.refNo = refNo; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getCreUsr() { return creUsr; }
    public void setCreUsr(String creUsr) { this.creUsr = creUsr; }
}

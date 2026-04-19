package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "loans")
public class Loan {

    @Id
    private Long loanId;

    @Indexed(unique = true)
    private String loanNo;

    @Indexed
    private Long custId;

    private Long acctId;
    private String loanTyp;
    private BigDecimal origAmt;
    private BigDecimal curBal;
    private BigDecimal intRt;
    private Integer termMths;
    private BigDecimal pmtAmt;
    private String pmtFreq = "MONTHLY";
    private LocalDateTime origDt;
    private LocalDateTime matDt;
    private LocalDateTime nextPmtDt;
    private LocalDateTime lastPmtDt;
    private BigDecimal lastPmtAmt;
    private Integer dlqDays = 0;
    private BigDecimal dlqAmt = BigDecimal.ZERO;
    private String stsCd = "PENDING";
    private String collDesc;
    private BigDecimal collVal;
    private BigDecimal intAccrued = BigDecimal.ZERO;
    private BigDecimal ytdInt = BigDecimal.ZERO;
    @Indexed
    private Long brId;
    private LocalDateTime creDt = LocalDateTime.now();
    private String creUsr;
    private LocalDateTime updDt;
    private String updUsr;

    public Long getLoanId() { return loanId; }
    public void setLoanId(Long loanId) { this.loanId = loanId; }
    public String getLoanNo() { return loanNo; }
    public void setLoanNo(String loanNo) { this.loanNo = loanNo; }
    public Long getCustId() { return custId; }
    public void setCustId(Long custId) { this.custId = custId; }
    public Long getAcctId() { return acctId; }
    public void setAcctId(Long acctId) { this.acctId = acctId; }
    public String getLoanTyp() { return loanTyp; }
    public void setLoanTyp(String loanTyp) { this.loanTyp = loanTyp; }
    public BigDecimal getOrigAmt() { return origAmt; }
    public void setOrigAmt(BigDecimal origAmt) { this.origAmt = origAmt; }
    public BigDecimal getCurBal() { return curBal; }
    public void setCurBal(BigDecimal curBal) { this.curBal = curBal; }
    public BigDecimal getIntRt() { return intRt; }
    public void setIntRt(BigDecimal intRt) { this.intRt = intRt; }
    public Integer getTermMths() { return termMths; }
    public void setTermMths(Integer termMths) { this.termMths = termMths; }
    public BigDecimal getPmtAmt() { return pmtAmt; }
    public void setPmtAmt(BigDecimal pmtAmt) { this.pmtAmt = pmtAmt; }
    public String getPmtFreq() { return pmtFreq; }
    public void setPmtFreq(String pmtFreq) { this.pmtFreq = pmtFreq; }
    public LocalDateTime getOrigDt() { return origDt; }
    public void setOrigDt(LocalDateTime origDt) { this.origDt = origDt; }
    public LocalDateTime getMatDt() { return matDt; }
    public void setMatDt(LocalDateTime matDt) { this.matDt = matDt; }
    public LocalDateTime getNextPmtDt() { return nextPmtDt; }
    public void setNextPmtDt(LocalDateTime nextPmtDt) { this.nextPmtDt = nextPmtDt; }
    public LocalDateTime getLastPmtDt() { return lastPmtDt; }
    public void setLastPmtDt(LocalDateTime lastPmtDt) { this.lastPmtDt = lastPmtDt; }
    public BigDecimal getLastPmtAmt() { return lastPmtAmt; }
    public void setLastPmtAmt(BigDecimal lastPmtAmt) { this.lastPmtAmt = lastPmtAmt; }
    public Integer getDlqDays() { return dlqDays; }
    public void setDlqDays(Integer dlqDays) { this.dlqDays = dlqDays; }
    public BigDecimal getDlqAmt() { return dlqAmt; }
    public void setDlqAmt(BigDecimal dlqAmt) { this.dlqAmt = dlqAmt; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public String getCollDesc() { return collDesc; }
    public void setCollDesc(String collDesc) { this.collDesc = collDesc; }
    public BigDecimal getCollVal() { return collVal; }
    public void setCollVal(BigDecimal collVal) { this.collVal = collVal; }
    public BigDecimal getIntAccrued() { return intAccrued; }
    public void setIntAccrued(BigDecimal intAccrued) { this.intAccrued = intAccrued; }
    public BigDecimal getYtdInt() { return ytdInt; }
    public void setYtdInt(BigDecimal ytdInt) { this.ytdInt = ytdInt; }
    public Long getBrId() { return brId; }
    public void setBrId(Long brId) { this.brId = brId; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getCreUsr() { return creUsr; }
    public void setCreUsr(String creUsr) { this.creUsr = creUsr; }
    public LocalDateTime getUpdDt() { return updDt; }
    public void setUpdDt(LocalDateTime updDt) { this.updDt = updDt; }
    public String getUpdUsr() { return updUsr; }
    public void setUpdUsr(String updUsr) { this.updUsr = updUsr; }
}

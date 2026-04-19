package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "accounts")
public class Account {

    @Id
    private Long acctId;

    @Indexed(unique = true)
    private String acctNo;

    @Indexed
    private String acctTyp;

    @Indexed
    private Long custId;

    private Long prodId;

    @Indexed
    private Long brId;

    private BigDecimal curBal = BigDecimal.ZERO;
    private BigDecimal avlBal = BigDecimal.ZERO;
    private BigDecimal holdAmt = BigDecimal.ZERO;
    private BigDecimal intRt;
    private BigDecimal odLimit = BigDecimal.ZERO;
    private String stsCd = "ACTIVE";
    private LocalDateTime openDt = LocalDateTime.now();
    private LocalDateTime closeDt;
    private LocalDateTime lastTxnDt;
    private LocalDateTime lastStmtDt;
    private BigDecimal intAccrued = BigDecimal.ZERO;
    private BigDecimal ytdInt = BigDecimal.ZERO;
    private LocalDateTime creDt = LocalDateTime.now();
    private String creUsr;
    private LocalDateTime updDt;
    private String updUsr;

    public Long getAcctId() { return acctId; }
    public void setAcctId(Long acctId) { this.acctId = acctId; }
    public String getAcctNo() { return acctNo; }
    public void setAcctNo(String acctNo) { this.acctNo = acctNo; }
    public String getAcctTyp() { return acctTyp; }
    public void setAcctTyp(String acctTyp) { this.acctTyp = acctTyp; }
    public Long getCustId() { return custId; }
    public void setCustId(Long custId) { this.custId = custId; }
    public Long getProdId() { return prodId; }
    public void setProdId(Long prodId) { this.prodId = prodId; }
    public Long getBrId() { return brId; }
    public void setBrId(Long brId) { this.brId = brId; }
    public BigDecimal getCurBal() { return curBal; }
    public void setCurBal(BigDecimal curBal) { this.curBal = curBal; }
    public BigDecimal getAvlBal() { return avlBal; }
    public void setAvlBal(BigDecimal avlBal) { this.avlBal = avlBal; }
    public BigDecimal getHoldAmt() { return holdAmt; }
    public void setHoldAmt(BigDecimal holdAmt) { this.holdAmt = holdAmt; }
    public BigDecimal getIntRt() { return intRt; }
    public void setIntRt(BigDecimal intRt) { this.intRt = intRt; }
    public BigDecimal getOdLimit() { return odLimit; }
    public void setOdLimit(BigDecimal odLimit) { this.odLimit = odLimit; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public LocalDateTime getOpenDt() { return openDt; }
    public void setOpenDt(LocalDateTime openDt) { this.openDt = openDt; }
    public LocalDateTime getCloseDt() { return closeDt; }
    public void setCloseDt(LocalDateTime closeDt) { this.closeDt = closeDt; }
    public LocalDateTime getLastTxnDt() { return lastTxnDt; }
    public void setLastTxnDt(LocalDateTime lastTxnDt) { this.lastTxnDt = lastTxnDt; }
    public LocalDateTime getLastStmtDt() { return lastStmtDt; }
    public void setLastStmtDt(LocalDateTime lastStmtDt) { this.lastStmtDt = lastStmtDt; }
    public BigDecimal getIntAccrued() { return intAccrued; }
    public void setIntAccrued(BigDecimal intAccrued) { this.intAccrued = intAccrued; }
    public BigDecimal getYtdInt() { return ytdInt; }
    public void setYtdInt(BigDecimal ytdInt) { this.ytdInt = ytdInt; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getCreUsr() { return creUsr; }
    public void setCreUsr(String creUsr) { this.creUsr = creUsr; }
    public LocalDateTime getUpdDt() { return updDt; }
    public void setUpdDt(LocalDateTime updDt) { this.updDt = updDt; }
    public String getUpdUsr() { return updUsr; }
    public void setUpdUsr(String updUsr) { this.updUsr = updUsr; }
}

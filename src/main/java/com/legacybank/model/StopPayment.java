package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "stop_payments")
public class StopPayment {

    @Id
    private Long stopId;

    @Indexed
    private Long acctId;

    private String chkNoFrom;
    private String chkNoTo;
    private String payee;
    private BigDecimal amt;
    private LocalDateTime effDt = LocalDateTime.now();
    private LocalDateTime expDt;
    private String stsCd = "ACTIVE";
    private BigDecimal feeAmt = new BigDecimal("30");
    private LocalDateTime creDt = LocalDateTime.now();
    private String creUsr;

    public Long getStopId() { return stopId; }
    public void setStopId(Long stopId) { this.stopId = stopId; }
    public Long getAcctId() { return acctId; }
    public void setAcctId(Long acctId) { this.acctId = acctId; }
    public String getChkNoFrom() { return chkNoFrom; }
    public void setChkNoFrom(String chkNoFrom) { this.chkNoFrom = chkNoFrom; }
    public String getChkNoTo() { return chkNoTo; }
    public void setChkNoTo(String chkNoTo) { this.chkNoTo = chkNoTo; }
    public String getPayee() { return payee; }
    public void setPayee(String payee) { this.payee = payee; }
    public BigDecimal getAmt() { return amt; }
    public void setAmt(BigDecimal amt) { this.amt = amt; }
    public LocalDateTime getEffDt() { return effDt; }
    public void setEffDt(LocalDateTime effDt) { this.effDt = effDt; }
    public LocalDateTime getExpDt() { return expDt; }
    public void setExpDt(LocalDateTime expDt) { this.expDt = expDt; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public BigDecimal getFeeAmt() { return feeAmt; }
    public void setFeeAmt(BigDecimal feeAmt) { this.feeAmt = feeAmt; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getCreUsr() { return creUsr; }
    public void setCreUsr(String creUsr) { this.creUsr = creUsr; }
}

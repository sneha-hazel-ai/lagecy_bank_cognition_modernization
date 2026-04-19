package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "account_holds")
public class AccountHold {

    @Id
    private Long holdId;

    @Indexed
    private Long acctId;

    private String holdTyp;
    private BigDecimal holdAmt;
    private LocalDateTime effDt = LocalDateTime.now();
    private LocalDateTime expDt;
    private String stsCd = "ACTIVE";
    private String reason;
    private LocalDateTime creDt = LocalDateTime.now();
    private String creUsr;

    public Long getHoldId() { return holdId; }
    public void setHoldId(Long holdId) { this.holdId = holdId; }
    public Long getAcctId() { return acctId; }
    public void setAcctId(Long acctId) { this.acctId = acctId; }
    public String getHoldTyp() { return holdTyp; }
    public void setHoldTyp(String holdTyp) { this.holdTyp = holdTyp; }
    public BigDecimal getHoldAmt() { return holdAmt; }
    public void setHoldAmt(BigDecimal holdAmt) { this.holdAmt = holdAmt; }
    public LocalDateTime getEffDt() { return effDt; }
    public void setEffDt(LocalDateTime effDt) { this.effDt = effDt; }
    public LocalDateTime getExpDt() { return expDt; }
    public void setExpDt(LocalDateTime expDt) { this.expDt = expDt; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public String getReason() { return reason; }
    public void setReason(String reason) { this.reason = reason; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getCreUsr() { return creUsr; }
    public void setCreUsr(String creUsr) { this.creUsr = creUsr; }
}

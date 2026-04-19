package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "wires")
public class Wire {

    @Id
    private Long wireId;

    @Indexed
    private Long acctId;

    private String wireTyp;
    private String wireDir;
    private BigDecimal amt;
    private String benNm;
    private String benAcct;
    private String benAba;
    private String benBank;
    private String origNm;
    private String origAcct;
    private String origAba;
    private String memo;
    private String stsCd = "PENDING";
    private String apprUsr;
    private LocalDateTime apprDt;
    private LocalDateTime creDt = LocalDateTime.now();
    private String creUsr;

    public Long getWireId() { return wireId; }
    public void setWireId(Long wireId) { this.wireId = wireId; }
    public Long getAcctId() { return acctId; }
    public void setAcctId(Long acctId) { this.acctId = acctId; }
    public String getWireTyp() { return wireTyp; }
    public void setWireTyp(String wireTyp) { this.wireTyp = wireTyp; }
    public String getWireDir() { return wireDir; }
    public void setWireDir(String wireDir) { this.wireDir = wireDir; }
    public BigDecimal getAmt() { return amt; }
    public void setAmt(BigDecimal amt) { this.amt = amt; }
    public String getBenNm() { return benNm; }
    public void setBenNm(String benNm) { this.benNm = benNm; }
    public String getBenAcct() { return benAcct; }
    public void setBenAcct(String benAcct) { this.benAcct = benAcct; }
    public String getBenAba() { return benAba; }
    public void setBenAba(String benAba) { this.benAba = benAba; }
    public String getBenBank() { return benBank; }
    public void setBenBank(String benBank) { this.benBank = benBank; }
    public String getOrigNm() { return origNm; }
    public void setOrigNm(String origNm) { this.origNm = origNm; }
    public String getOrigAcct() { return origAcct; }
    public void setOrigAcct(String origAcct) { this.origAcct = origAcct; }
    public String getOrigAba() { return origAba; }
    public void setOrigAba(String origAba) { this.origAba = origAba; }
    public String getMemo() { return memo; }
    public void setMemo(String memo) { this.memo = memo; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public String getApprUsr() { return apprUsr; }
    public void setApprUsr(String apprUsr) { this.apprUsr = apprUsr; }
    public LocalDateTime getApprDt() { return apprDt; }
    public void setApprDt(LocalDateTime apprDt) { this.apprDt = apprDt; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getCreUsr() { return creUsr; }
    public void setCreUsr(String creUsr) { this.creUsr = creUsr; }
}

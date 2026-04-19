package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "certificates_of_deposit")
public class CertificateOfDeposit {

    @Id
    private Long cdId;

    @Indexed
    private Long acctId;

    private BigDecimal prinAmt;
    private BigDecimal intRt;
    private Integer termMths;
    private LocalDateTime matDt;
    private String renewTyp = "AUTO";
    private BigDecimal penaltyRt;
    private String stsCd = "ACTIVE";
    private LocalDateTime creDt = LocalDateTime.now();

    public Long getCdId() { return cdId; }
    public void setCdId(Long cdId) { this.cdId = cdId; }
    public Long getAcctId() { return acctId; }
    public void setAcctId(Long acctId) { this.acctId = acctId; }
    public BigDecimal getPrinAmt() { return prinAmt; }
    public void setPrinAmt(BigDecimal prinAmt) { this.prinAmt = prinAmt; }
    public BigDecimal getIntRt() { return intRt; }
    public void setIntRt(BigDecimal intRt) { this.intRt = intRt; }
    public Integer getTermMths() { return termMths; }
    public void setTermMths(Integer termMths) { this.termMths = termMths; }
    public LocalDateTime getMatDt() { return matDt; }
    public void setMatDt(LocalDateTime matDt) { this.matDt = matDt; }
    public String getRenewTyp() { return renewTyp; }
    public void setRenewTyp(String renewTyp) { this.renewTyp = renewTyp; }
    public BigDecimal getPenaltyRt() { return penaltyRt; }
    public void setPenaltyRt(BigDecimal penaltyRt) { this.penaltyRt = penaltyRt; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
}

package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "fee_transactions")
public class FeeTransaction {

    @Id
    private Long feeId;

    @Indexed
    private Long acctId;

    private String feeTyp;
    private BigDecimal feeAmt;
    private LocalDateTime feeDt = LocalDateTime.now();
    private String waived = "N";
    private Long refId;
    private LocalDateTime creDt = LocalDateTime.now();

    public Long getFeeId() { return feeId; }
    public void setFeeId(Long feeId) { this.feeId = feeId; }
    public Long getAcctId() { return acctId; }
    public void setAcctId(Long acctId) { this.acctId = acctId; }
    public String getFeeTyp() { return feeTyp; }
    public void setFeeTyp(String feeTyp) { this.feeTyp = feeTyp; }
    public BigDecimal getFeeAmt() { return feeAmt; }
    public void setFeeAmt(BigDecimal feeAmt) { this.feeAmt = feeAmt; }
    public LocalDateTime getFeeDt() { return feeDt; }
    public void setFeeDt(LocalDateTime feeDt) { this.feeDt = feeDt; }
    public String getWaived() { return waived; }
    public void setWaived(String waived) { this.waived = waived; }
    public Long getRefId() { return refId; }
    public void setRefId(Long refId) { this.refId = refId; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
}

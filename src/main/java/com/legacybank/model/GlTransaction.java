package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "gl_transactions")
public class GlTransaction {

    @Id
    private Long glTxnId;

    @Indexed
    private Long glId;

    private LocalDateTime txnDt = LocalDateTime.now();
    private BigDecimal drAmt = BigDecimal.ZERO;
    private BigDecimal crAmt = BigDecimal.ZERO;
    private String descr;
    private String refTyp;
    private Long refId;
    private LocalDateTime creDt = LocalDateTime.now();
    private String creUsr;

    public Long getGlTxnId() { return glTxnId; }
    public void setGlTxnId(Long glTxnId) { this.glTxnId = glTxnId; }
    public Long getGlId() { return glId; }
    public void setGlId(Long glId) { this.glId = glId; }
    public LocalDateTime getTxnDt() { return txnDt; }
    public void setTxnDt(LocalDateTime txnDt) { this.txnDt = txnDt; }
    public BigDecimal getDrAmt() { return drAmt; }
    public void setDrAmt(BigDecimal drAmt) { this.drAmt = drAmt; }
    public BigDecimal getCrAmt() { return crAmt; }
    public void setCrAmt(BigDecimal crAmt) { this.crAmt = crAmt; }
    public String getDescr() { return descr; }
    public void setDescr(String descr) { this.descr = descr; }
    public String getRefTyp() { return refTyp; }
    public void setRefTyp(String refTyp) { this.refTyp = refTyp; }
    public Long getRefId() { return refId; }
    public void setRefId(Long refId) { this.refId = refId; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getCreUsr() { return creUsr; }
    public void setCreUsr(String creUsr) { this.creUsr = creUsr; }
}

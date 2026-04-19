package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "transactions")
public class Transaction {

    @Id
    private Long txnId;

    @Indexed
    private Long acctId;

    private String txnTyp;
    private BigDecimal txnAmt;
    private LocalDateTime txnDt = LocalDateTime.now();
    private LocalDateTime postDt;
    private LocalDateTime effDt;
    private String refNo;
    private String descr;
    private String stsCd = "POSTED";
    private Long brId;
    private String usrId;
    private Long batchId;
    private LocalDateTime creDt = LocalDateTime.now();

    public Long getTxnId() { return txnId; }
    public void setTxnId(Long txnId) { this.txnId = txnId; }
    public Long getAcctId() { return acctId; }
    public void setAcctId(Long acctId) { this.acctId = acctId; }
    public String getTxnTyp() { return txnTyp; }
    public void setTxnTyp(String txnTyp) { this.txnTyp = txnTyp; }
    public BigDecimal getTxnAmt() { return txnAmt; }
    public void setTxnAmt(BigDecimal txnAmt) { this.txnAmt = txnAmt; }
    public LocalDateTime getTxnDt() { return txnDt; }
    public void setTxnDt(LocalDateTime txnDt) { this.txnDt = txnDt; }
    public LocalDateTime getPostDt() { return postDt; }
    public void setPostDt(LocalDateTime postDt) { this.postDt = postDt; }
    public LocalDateTime getEffDt() { return effDt; }
    public void setEffDt(LocalDateTime effDt) { this.effDt = effDt; }
    public String getRefNo() { return refNo; }
    public void setRefNo(String refNo) { this.refNo = refNo; }
    public String getDescr() { return descr; }
    public void setDescr(String descr) { this.descr = descr; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public Long getBrId() { return brId; }
    public void setBrId(Long brId) { this.brId = brId; }
    public String getUsrId() { return usrId; }
    public void setUsrId(String usrId) { this.usrId = usrId; }
    public Long getBatchId() { return batchId; }
    public void setBatchId(Long batchId) { this.batchId = batchId; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
}

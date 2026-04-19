package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.time.LocalDateTime;

@Document(collection = "audit_logs")
public class AuditLog {

    @Id
    private Long audId;

    @Indexed
    private String tblNm;

    private Long recId;
    private String actCd;
    private String actDesc;
    private String oldVal;
    private String newVal;
    private String usrId;
    private LocalDateTime audDt = LocalDateTime.now();

    public Long getAudId() { return audId; }
    public void setAudId(Long audId) { this.audId = audId; }
    public String getTblNm() { return tblNm; }
    public void setTblNm(String tblNm) { this.tblNm = tblNm; }
    public Long getRecId() { return recId; }
    public void setRecId(Long recId) { this.recId = recId; }
    public String getActCd() { return actCd; }
    public void setActCd(String actCd) { this.actCd = actCd; }
    public String getActDesc() { return actDesc; }
    public void setActDesc(String actDesc) { this.actDesc = actDesc; }
    public String getOldVal() { return oldVal; }
    public void setOldVal(String oldVal) { this.oldVal = oldVal; }
    public String getNewVal() { return newVal; }
    public void setNewVal(String newVal) { this.newVal = newVal; }
    public String getUsrId() { return usrId; }
    public void setUsrId(String usrId) { this.usrId = usrId; }
    public LocalDateTime getAudDt() { return audDt; }
    public void setAudDt(LocalDateTime audDt) { this.audDt = audDt; }
}

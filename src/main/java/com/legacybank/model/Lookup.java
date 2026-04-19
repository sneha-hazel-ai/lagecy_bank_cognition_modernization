package com.legacybank.model;

import org.springframework.data.mongodb.core.mapping.Document;

import java.time.LocalDateTime;

@Document(collection = "lookups")
public class Lookup {

    private String lkpTyp;
    private String lkpCd;
    private String lkpVal;
    private String lkpDesc;
    private String isActive = "Y";
    private LocalDateTime creDt = LocalDateTime.now();
    private LocalDateTime updDt;

    public String getLkpTyp() { return lkpTyp; }
    public void setLkpTyp(String lkpTyp) { this.lkpTyp = lkpTyp; }
    public String getLkpCd() { return lkpCd; }
    public void setLkpCd(String lkpCd) { this.lkpCd = lkpCd; }
    public String getLkpVal() { return lkpVal; }
    public void setLkpVal(String lkpVal) { this.lkpVal = lkpVal; }
    public String getLkpDesc() { return lkpDesc; }
    public void setLkpDesc(String lkpDesc) { this.lkpDesc = lkpDesc; }
    public String getIsActive() { return isActive; }
    public void setIsActive(String isActive) { this.isActive = isActive; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public LocalDateTime getUpdDt() { return updDt; }
    public void setUpdDt(LocalDateTime updDt) { this.updDt = updDt; }
}

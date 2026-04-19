package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "gl_accounts")
public class GlAccount {

    @Id
    private Long glId;

    @Indexed(unique = true)
    private String glAcct;

    private String glNm;
    private String glTyp;
    private String glCat;
    private BigDecimal curBal = BigDecimal.ZERO;
    private String isActive = "Y";
    private LocalDateTime creDt = LocalDateTime.now();

    public Long getGlId() { return glId; }
    public void setGlId(Long glId) { this.glId = glId; }
    public String getGlAcct() { return glAcct; }
    public void setGlAcct(String glAcct) { this.glAcct = glAcct; }
    public String getGlNm() { return glNm; }
    public void setGlNm(String glNm) { this.glNm = glNm; }
    public String getGlTyp() { return glTyp; }
    public void setGlTyp(String glTyp) { this.glTyp = glTyp; }
    public String getGlCat() { return glCat; }
    public void setGlCat(String glCat) { this.glCat = glCat; }
    public BigDecimal getCurBal() { return curBal; }
    public void setCurBal(BigDecimal curBal) { this.curBal = curBal; }
    public String getIsActive() { return isActive; }
    public void setIsActive(String isActive) { this.isActive = isActive; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
}

package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "products")
public class Product {

    @Id
    private Long prodId;

    @Indexed(unique = true)
    private String prodCd;

    private String prodNm;
    private String prodTyp;
    private BigDecimal intRt;
    private BigDecimal minBal = BigDecimal.ZERO;
    private BigDecimal mnthFee = BigDecimal.ZERO;
    private BigDecimal odFee = new BigDecimal("35");
    private BigDecimal nsfFee = new BigDecimal("35");
    private String isActive = "Y";
    private LocalDateTime creDt = LocalDateTime.now();

    public Long getProdId() { return prodId; }
    public void setProdId(Long prodId) { this.prodId = prodId; }
    public String getProdCd() { return prodCd; }
    public void setProdCd(String prodCd) { this.prodCd = prodCd; }
    public String getProdNm() { return prodNm; }
    public void setProdNm(String prodNm) { this.prodNm = prodNm; }
    public String getProdTyp() { return prodTyp; }
    public void setProdTyp(String prodTyp) { this.prodTyp = prodTyp; }
    public BigDecimal getIntRt() { return intRt; }
    public void setIntRt(BigDecimal intRt) { this.intRt = intRt; }
    public BigDecimal getMinBal() { return minBal; }
    public void setMinBal(BigDecimal minBal) { this.minBal = minBal; }
    public BigDecimal getMnthFee() { return mnthFee; }
    public void setMnthFee(BigDecimal mnthFee) { this.mnthFee = mnthFee; }
    public BigDecimal getOdFee() { return odFee; }
    public void setOdFee(BigDecimal odFee) { this.odFee = odFee; }
    public BigDecimal getNsfFee() { return nsfFee; }
    public void setNsfFee(BigDecimal nsfFee) { this.nsfFee = nsfFee; }
    public String getIsActive() { return isActive; }
    public void setIsActive(String isActive) { this.isActive = isActive; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
}

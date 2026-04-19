package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Document(collection = "branches")
public class Branch {

    @Id
    private Long brId;

    private String brNm;

    @Indexed(unique = true)
    private String brCd;

    private String addr1;
    private String addr2;
    private String city;
    private String stCd;
    private String zip;
    private String ph;
    private String mgrNm;
    private String stsCd = "ACTIVE";
    private String abaNo;
    private LocalDateTime creDt = LocalDateTime.now();
    private LocalDateTime updDt;

    public Long getBrId() { return brId; }
    public void setBrId(Long brId) { this.brId = brId; }
    public String getBrNm() { return brNm; }
    public void setBrNm(String brNm) { this.brNm = brNm; }
    public String getBrCd() { return brCd; }
    public void setBrCd(String brCd) { this.brCd = brCd; }
    public String getAddr1() { return addr1; }
    public void setAddr1(String addr1) { this.addr1 = addr1; }
    public String getAddr2() { return addr2; }
    public void setAddr2(String addr2) { this.addr2 = addr2; }
    public String getCity() { return city; }
    public void setCity(String city) { this.city = city; }
    public String getStCd() { return stCd; }
    public void setStCd(String stCd) { this.stCd = stCd; }
    public String getZip() { return zip; }
    public void setZip(String zip) { this.zip = zip; }
    public String getPh() { return ph; }
    public void setPh(String ph) { this.ph = ph; }
    public String getMgrNm() { return mgrNm; }
    public void setMgrNm(String mgrNm) { this.mgrNm = mgrNm; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public String getAbaNo() { return abaNo; }
    public void setAbaNo(String abaNo) { this.abaNo = abaNo; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public LocalDateTime getUpdDt() { return updDt; }
    public void setUpdDt(LocalDateTime updDt) { this.updDt = updDt; }
}

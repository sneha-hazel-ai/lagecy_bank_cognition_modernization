package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.time.LocalDate;
import java.time.LocalDateTime;

@Document(collection = "customers")
public class Customer {

    @Id
    private Long custId;

    private String custTyp;
    private String frstNm;
    @Indexed
    private String lastNm;
    private String midNm;
    private String busNm;
    @Indexed
    private String ssnTin;
    private LocalDate dob;
    private String addr1;
    private String addr2;
    private String city;
    private String stCd;
    private String zip;
    private String phHm;
    private String phWk;
    private String phMb;
    private String email;
    private String dlNo;
    private String dlSt;
    private String riskRtg = "LOW";
    private String stsCd = "ACTIVE";
    private LocalDateTime kycDt;
    private String cipSts;
    @Indexed
    private Long brId;
    private LocalDateTime creDt = LocalDateTime.now();
    private String creUsr;
    private LocalDateTime updDt;
    private String updUsr;

    public Long getCustId() { return custId; }
    public void setCustId(Long custId) { this.custId = custId; }
    public String getCustTyp() { return custTyp; }
    public void setCustTyp(String custTyp) { this.custTyp = custTyp; }
    public String getFrstNm() { return frstNm; }
    public void setFrstNm(String frstNm) { this.frstNm = frstNm; }
    public String getLastNm() { return lastNm; }
    public void setLastNm(String lastNm) { this.lastNm = lastNm; }
    public String getMidNm() { return midNm; }
    public void setMidNm(String midNm) { this.midNm = midNm; }
    public String getBusNm() { return busNm; }
    public void setBusNm(String busNm) { this.busNm = busNm; }
    public String getSsnTin() { return ssnTin; }
    public void setSsnTin(String ssnTin) { this.ssnTin = ssnTin; }
    public LocalDate getDob() { return dob; }
    public void setDob(LocalDate dob) { this.dob = dob; }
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
    public String getPhHm() { return phHm; }
    public void setPhHm(String phHm) { this.phHm = phHm; }
    public String getPhWk() { return phWk; }
    public void setPhWk(String phWk) { this.phWk = phWk; }
    public String getPhMb() { return phMb; }
    public void setPhMb(String phMb) { this.phMb = phMb; }
    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }
    public String getDlNo() { return dlNo; }
    public void setDlNo(String dlNo) { this.dlNo = dlNo; }
    public String getDlSt() { return dlSt; }
    public void setDlSt(String dlSt) { this.dlSt = dlSt; }
    public String getRiskRtg() { return riskRtg; }
    public void setRiskRtg(String riskRtg) { this.riskRtg = riskRtg; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public LocalDateTime getKycDt() { return kycDt; }
    public void setKycDt(LocalDateTime kycDt) { this.kycDt = kycDt; }
    public String getCipSts() { return cipSts; }
    public void setCipSts(String cipSts) { this.cipSts = cipSts; }
    public Long getBrId() { return brId; }
    public void setBrId(Long brId) { this.brId = brId; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getCreUsr() { return creUsr; }
    public void setCreUsr(String creUsr) { this.creUsr = creUsr; }
    public LocalDateTime getUpdDt() { return updDt; }
    public void setUpdDt(LocalDateTime updDt) { this.updDt = updDt; }
    public String getUpdUsr() { return updUsr; }
    public void setUpdUsr(String updUsr) { this.updUsr = updUsr; }
}

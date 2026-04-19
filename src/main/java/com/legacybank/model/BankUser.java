package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;

import java.time.LocalDateTime;

@Document(collection = "users")
public class BankUser {

    @Id
    private String usrId;

    private String usrNm;
    private String pwdHash;
    private String roleCd;
    private Long brId;
    private String isActive = "Y";
    private LocalDateTime lastLogin;
    private Integer failCnt = 0;
    private LocalDateTime lockDt;
    private LocalDateTime pwdExpDt;
    private LocalDateTime creDt = LocalDateTime.now();
    private LocalDateTime updDt;

    public String getUsrId() { return usrId; }
    public void setUsrId(String usrId) { this.usrId = usrId; }
    public String getUsrNm() { return usrNm; }
    public void setUsrNm(String usrNm) { this.usrNm = usrNm; }
    public String getPwdHash() { return pwdHash; }
    public void setPwdHash(String pwdHash) { this.pwdHash = pwdHash; }
    public String getRoleCd() { return roleCd; }
    public void setRoleCd(String roleCd) { this.roleCd = roleCd; }
    public Long getBrId() { return brId; }
    public void setBrId(Long brId) { this.brId = brId; }
    public String getIsActive() { return isActive; }
    public void setIsActive(String isActive) { this.isActive = isActive; }
    public LocalDateTime getLastLogin() { return lastLogin; }
    public void setLastLogin(LocalDateTime lastLogin) { this.lastLogin = lastLogin; }
    public Integer getFailCnt() { return failCnt; }
    public void setFailCnt(Integer failCnt) { this.failCnt = failCnt; }
    public LocalDateTime getLockDt() { return lockDt; }
    public void setLockDt(LocalDateTime lockDt) { this.lockDt = lockDt; }
    public LocalDateTime getPwdExpDt() { return pwdExpDt; }
    public void setPwdExpDt(LocalDateTime pwdExpDt) { this.pwdExpDt = pwdExpDt; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public LocalDateTime getUpdDt() { return updDt; }
    public void setUpdDt(LocalDateTime updDt) { this.updDt = updDt; }
}

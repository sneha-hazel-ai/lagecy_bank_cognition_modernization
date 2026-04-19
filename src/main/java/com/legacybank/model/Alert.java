package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.index.Indexed;
import org.springframework.data.mongodb.core.mapping.Document;

import java.time.LocalDateTime;

@Document(collection = "alerts")
public class Alert {

    @Id
    private Long alertId;

    @Indexed
    private String alertTyp;

    private String alertLvl;
    private String alertMsg;
    private String refTyp;
    private Long refId;
    private LocalDateTime creDt = LocalDateTime.now();
    private String stsCd = "NEW";

    public Long getAlertId() { return alertId; }
    public void setAlertId(Long alertId) { this.alertId = alertId; }
    public String getAlertTyp() { return alertTyp; }
    public void setAlertTyp(String alertTyp) { this.alertTyp = alertTyp; }
    public String getAlertLvl() { return alertLvl; }
    public void setAlertLvl(String alertLvl) { this.alertLvl = alertLvl; }
    public String getAlertMsg() { return alertMsg; }
    public void setAlertMsg(String alertMsg) { this.alertMsg = alertMsg; }
    public String getRefTyp() { return refTyp; }
    public void setRefTyp(String refTyp) { this.refTyp = refTyp; }
    public Long getRefId() { return refId; }
    public void setRefId(Long refId) { this.refId = refId; }
    public LocalDateTime getCreDt() { return creDt; }
    public void setCreDt(LocalDateTime creDt) { this.creDt = creDt; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
}

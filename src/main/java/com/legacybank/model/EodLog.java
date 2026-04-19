package com.legacybank.model;

import org.springframework.data.annotation.Id;
import org.springframework.data.mongodb.core.mapping.Document;

import java.time.LocalDateTime;

@Document(collection = "eod_logs")
public class EodLog {

    @Id
    private Long logId;

    private LocalDateTime busDt;
    private LocalDateTime strtDt;
    private LocalDateTime endDt;
    private String stsCd;
    private String logTyp;
    private Integer totJobs;
    private Integer failJobs;
    private String errMsg;

    public Long getLogId() { return logId; }
    public void setLogId(Long logId) { this.logId = logId; }
    public LocalDateTime getBusDt() { return busDt; }
    public void setBusDt(LocalDateTime busDt) { this.busDt = busDt; }
    public LocalDateTime getStrtDt() { return strtDt; }
    public void setStrtDt(LocalDateTime strtDt) { this.strtDt = strtDt; }
    public LocalDateTime getEndDt() { return endDt; }
    public void setEndDt(LocalDateTime endDt) { this.endDt = endDt; }
    public String getStsCd() { return stsCd; }
    public void setStsCd(String stsCd) { this.stsCd = stsCd; }
    public String getLogTyp() { return logTyp; }
    public void setLogTyp(String logTyp) { this.logTyp = logTyp; }
    public Integer getTotJobs() { return totJobs; }
    public void setTotJobs(Integer totJobs) { this.totJobs = totJobs; }
    public Integer getFailJobs() { return failJobs; }
    public void setFailJobs(Integer failJobs) { this.failJobs = failJobs; }
    public String getErrMsg() { return errMsg; }
    public void setErrMsg(String errMsg) { this.errMsg = errMsg; }
}

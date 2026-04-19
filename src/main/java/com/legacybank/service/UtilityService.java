package com.legacybank.service;

import com.legacybank.model.Alert;
import com.legacybank.model.AuditLog;
import com.legacybank.model.Lookup;
import com.legacybank.repository.AlertRepository;
import com.legacybank.repository.AuditLogRepository;
import com.legacybank.repository.LookupRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.text.NumberFormat;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.concurrent.atomic.AtomicReference;
import java.util.regex.Pattern;

@Service
public class UtilityService {

    private final SequenceService sequenceService;
    private final AuditLogRepository auditLogRepository;
    private final AlertRepository alertRepository;
    private final LookupRepository lookupRepository;

    private final AtomicReference<String> currentUser = new AtomicReference<>();
    private final AtomicReference<Long> currentBranch = new AtomicReference<>();
    private final AtomicReference<LocalDateTime> currentDate = new AtomicReference<>();
    private final AtomicReference<LocalDate> businessDate = new AtomicReference<>();

    private static final Pattern EMAIL_PATTERN = Pattern.compile("^[^@]+@[^@]+\\.[^@]+$");
    private static final DateTimeFormatter DATE_FMT = DateTimeFormatter.ofPattern("yyyyMMdd");

    public UtilityService(SequenceService sequenceService,
                          AuditLogRepository auditLogRepository,
                          AlertRepository alertRepository,
                          LookupRepository lookupRepository) {
        this.sequenceService = sequenceService;
        this.auditLogRepository = auditLogRepository;
        this.alertRepository = alertRepository;
        this.lookupRepository = lookupRepository;
    }

    public String getCurrentUser() { return currentUser.get(); }
    public void setCurrentUser(String usr) { currentUser.set(usr != null ? usr.toUpperCase() : null); }
    public Long getCurrentBranch() { return currentBranch.get(); }
    public void setCurrentBranch(Long br) { currentBranch.set(br); }
    public LocalDateTime getCurrentDate() { return currentDate.get(); }
    public void setCurrentDate(LocalDateTime dt) { currentDate.set(dt); }
    public LocalDate getBusinessDate() { return businessDate.get(); }
    public void setBusinessDate(LocalDate dt) { businessDate.set(dt); }

    public LocalDate getBusinessDay() {
        LocalDate dt = LocalDate.now();
        while (!isBusinessDay(dt)) {
            dt = dt.minusDays(1);
        }
        return dt;
    }

    public boolean isBusinessDay(LocalDate dt) {
        DayOfWeek dow = dt.getDayOfWeek();
        if (dow == DayOfWeek.SATURDAY || dow == DayOfWeek.SUNDAY) {
            return false;
        }
        long holidayCount = lookupRepository.countByLkpTypAndLkpCdAndIsActive(
                "HOLIDAY", dt.format(DATE_FMT), "Y");
        return holidayCount == 0;
    }

    public LocalDate nextBusinessDay(LocalDate dt) {
        LocalDate next = dt.plusDays(1);
        while (!isBusinessDay(next)) {
            next = next.plusDays(1);
        }
        return next;
    }

    public String generateAccountNo(String typ) {
        String pfx = switch (typ) {
            case "DDA" -> "1010";
            case "SAV" -> "2020";
            case "MMA" -> "3030";
            case "CD" -> "4040";
            case "LOAN" -> "5050";
            default -> "9090";
        };
        long seq = sequenceService.nextAcctId();
        String base = pfx + String.format("%05d", seq);
        String chk = luhnCheck(base);
        return base + chk;
    }

    public String luhnCheck(String number) {
        int sum = 0;
        int len = number.length();
        for (int i = len - 1; i >= 0; i--) {
            int digit = Character.getNumericValue(number.charAt(i));
            if ((len - 1 - i) % 2 == 0) {
                int dbl = digit * 2;
                if (dbl > 9) dbl -= 9;
                sum += dbl;
            } else {
                sum += digit;
            }
        }
        return String.valueOf((10 - (sum % 10)) % 10);
    }

    public boolean isValidSsn(String ssn) {
        if (ssn == null) return false;
        String clean = ssn.replaceAll("\\D", "");
        if (clean.length() != 9) return false;
        if (clean.startsWith("000") || clean.startsWith("666") || clean.charAt(0) == '9') return false;
        if (clean.substring(3, 5).equals("00")) return false;
        if (clean.substring(5).equals("0000")) return false;
        return true;
    }

    public boolean isValidEmail(String email) {
        if (email == null || email.length() < 5) return false;
        return EMAIL_PATTERN.matcher(email).matches();
    }

    public boolean isValidPhone(String ph) {
        if (ph == null) return false;
        String clean = ph.replaceAll("\\D", "");
        return clean.length() == 10 || clean.length() == 11;
    }

    public boolean isValidAba(String aba) {
        if (aba == null || aba.length() != 9) return false;
        for (char c : aba.toCharArray()) {
            if (!Character.isDigit(c)) return false;
        }
        int sum = 3 * (digit(aba, 0) + digit(aba, 3) + digit(aba, 6))
                + 7 * (digit(aba, 1) + digit(aba, 4) + digit(aba, 7))
                + (digit(aba, 2) + digit(aba, 5) + digit(aba, 8));
        return sum % 10 == 0;
    }

    private int digit(String s, int i) {
        return Character.getNumericValue(s.charAt(i));
    }

    public String maskSsn(String ssn) {
        if (ssn == null || ssn.length() < 4) return "***";
        return "XXX-XX-" + ssn.substring(ssn.length() - 4);
    }

    public String maskAcct(String acct) {
        if (acct == null || acct.length() < 4) return "****";
        return "*".repeat(acct.length() - 4) + acct.substring(acct.length() - 4);
    }

    public void logAudit(String tblNm, Long recId, String actCd, String actDesc) {
        logAudit(tblNm, recId, actCd, actDesc, null, null);
    }

    public void logAudit(String tblNm, Long recId, String actCd, String actDesc,
                         String oldVal, String newVal) {
        AuditLog log = new AuditLog();
        log.setAudId(sequenceService.nextAudId());
        log.setTblNm(tblNm);
        log.setRecId(recId);
        log.setActCd(actCd);
        log.setActDesc(actDesc);
        log.setOldVal(oldVal);
        log.setNewVal(newVal);
        log.setUsrId(getCurrentUser());
        log.setAudDt(LocalDateTime.now());
        auditLogRepository.save(log);
    }

    public void generateAlert(String typ, String lvl, String msg, String refTyp, Long refId) {
        Alert alert = new Alert();
        alert.setAlertId(sequenceService.nextAlertId());
        alert.setAlertTyp(typ);
        alert.setAlertLvl(lvl);
        alert.setAlertMsg(msg);
        alert.setRefTyp(refTyp);
        alert.setRefId(refId);
        alert.setCreDt(LocalDateTime.now());
        alert.setStsCd("NEW");
        alertRepository.save(alert);
    }

    public String lookupValue(String typ, String cd) {
        return lookupRepository.findByLkpTypAndLkpCdAndIsActive(typ, cd, "Y")
                .map(Lookup::getLkpVal)
                .orElse(null);
    }

    public String formatAmount(BigDecimal amt) {
        if (amt == null) return "$0.00";
        NumberFormat fmt = NumberFormat.getCurrencyInstance(Locale.US);
        return fmt.format(amt);
    }

    public String stripNonNumeric(String str) {
        if (str == null) return "";
        return str.replaceAll("\\D", "");
    }
}

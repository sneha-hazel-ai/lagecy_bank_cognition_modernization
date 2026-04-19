package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.Customer;
import com.legacybank.repository.AccountRepository;
import com.legacybank.repository.CustomerRepository;
import com.legacybank.repository.LoanRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

@Service
public class CustomerService {

    private final CustomerRepository customerRepository;
    private final AccountRepository accountRepository;
    private final LoanRepository loanRepository;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    public CustomerService(CustomerRepository customerRepository,
                           AccountRepository accountRepository,
                           LoanRepository loanRepository,
                           SequenceService sequenceService,
                           UtilityService utilityService) {
        this.customerRepository = customerRepository;
        this.accountRepository = accountRepository;
        this.loanRepository = loanRepository;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    public Long createCustomer(String typ, String frst, String last, String mid,
                               String bus, String ssn, LocalDate dob,
                               String addr1, String addr2, String city, String st, String zip,
                               String phHm, String phWk, String phMb, String email,
                               String dl, String dlSt, Long brId) {
        if (!List.of("IND", "BUS", "TRUST").contains(typ)) {
            throw new BankException(20101, "Invalid customer type: " + typ);
        }
        if ("IND".equals(typ) && (frst == null || last == null)) {
            throw new BankException(20102, "First and last name required for individual");
        }
        if ("BUS".equals(typ) && bus == null) {
            throw new BankException(20103, "Business name required");
        }
        if (ssn != null) {
            if (!utilityService.isValidSsn(ssn)) {
                throw new BankException(20104, "Invalid SSN/TIN format");
            }
            long cnt = customerRepository.countBySsnTinAndStsCdNot(ssn, "CLOSED");
            if (cnt > 0) {
                throw new BankException(20105, "Duplicate SSN/TIN on file");
            }
        }
        if (email != null && !utilityService.isValidEmail(email)) {
            throw new BankException(20106, "Invalid email format");
        }
        if (dob != null && dob.isAfter(LocalDate.now().minusYears(18))) {
            throw new BankException(20107, "Customer must be at least 18");
        }

        long custId = sequenceService.nextCustId();
        Customer cust = new Customer();
        cust.setCustId(custId);
        cust.setCustTyp(typ);
        cust.setFrstNm(frst != null ? frst.toUpperCase() : null);
        cust.setLastNm(last != null ? last.toUpperCase() : null);
        cust.setMidNm(mid != null ? mid.toUpperCase() : null);
        cust.setBusNm(bus != null ? bus.toUpperCase() : null);
        cust.setSsnTin(ssn);
        cust.setDob(dob);
        cust.setAddr1(addr1);
        cust.setAddr2(addr2);
        cust.setCity(city);
        cust.setStCd(st);
        cust.setZip(zip);
        cust.setPhHm(phHm);
        cust.setPhWk(phWk);
        cust.setPhMb(phMb);
        cust.setEmail(email != null ? email.toLowerCase() : null);
        cust.setDlNo(dl);
        cust.setDlSt(dlSt);
        cust.setRiskRtg("LOW");
        cust.setStsCd("ACTIVE");
        cust.setCipSts("PENDING");
        cust.setBrId(brId != null ? brId : utilityService.getCurrentBranch());
        cust.setCreDt(LocalDateTime.now());
        cust.setCreUsr(utilityService.getCurrentUser());

        customerRepository.save(cust);
        utilityService.logAudit("BNK_CUST", custId, "INSERT", "New customer: " + last + ", " + frst);
        return custId;
    }

    public Customer getCustomer(Long custId) {
        return customerRepository.findById(custId)
                .orElseThrow(() -> new BankException(20110, "Customer not found: " + custId));
    }

    public Customer getCustomerBySsn(String ssn) {
        return customerRepository.findBySsnTinAndStsCdNot(ssn, "CLOSED")
                .orElseThrow(() -> new BankException(20111, "No customer found for SSN"));
    }

    public void updateCustomer(Long custId, String field, String value) {
        Customer cust = getCustomer(custId);
        String oldVal = getFieldValue(cust, field);
        setFieldValue(cust, field, value);
        cust.setUpdDt(LocalDateTime.now());
        cust.setUpdUsr(utilityService.getCurrentUser());
        customerRepository.save(cust);
        utilityService.logAudit("BNK_CUST", custId, "UPDATE", field + " changed", oldVal, value);
    }

    public void closeCustomer(Long custId) {
        long acctCnt = accountRepository.countByCustIdAndStsCd(custId, "ACTIVE");
        if (acctCnt > 0) {
            throw new BankException(20114, "Cannot close customer with " + acctCnt + " active accounts");
        }
        long loanCnt = loanRepository.countByCustIdAndStsCd(custId, "ACTIVE");
        if (loanCnt > 0) {
            throw new BankException(20115, "Cannot close customer with active loans");
        }
        Customer cust = getCustomer(custId);
        cust.setStsCd("CLOSED");
        cust.setUpdDt(LocalDateTime.now());
        cust.setUpdUsr(utilityService.getCurrentUser());
        customerRepository.save(cust);
        utilityService.logAudit("BNK_CUST", custId, "CLOSE", "Customer closed");
    }

    public List<Customer> searchCustomers(String lastNm, String frstNm, String ssn, String ph) {
        return customerRepository.searchCustomers(lastNm, frstNm, ssn, ph);
    }

    public void mergeCustomers(Long fromId, Long toId) {
        Customer from = getCustomer(fromId);
        Customer to = getCustomer(toId);
        if ("CLOSED".equals(from.getStsCd()) || "CLOSED".equals(to.getStsCd())) {
            throw new BankException(20116, "Cannot merge closed customers");
        }
        accountRepository.findByCustIdAndStsCd(fromId, "ACTIVE").forEach(acct -> {
            acct.setCustId(toId);
            acct.setUpdDt(LocalDateTime.now());
            accountRepository.save(acct);
        });
        loanRepository.findByCustIdAndStsCd(fromId, "ACTIVE").forEach(loan -> {
            loan.setCustId(toId);
            loan.setUpdDt(LocalDateTime.now());
            loanRepository.save(loan);
        });
        from.setStsCd("MERGED");
        from.setUpdDt(LocalDateTime.now());
        from.setUpdUsr(utilityService.getCurrentUser());
        customerRepository.save(from);
        utilityService.logAudit("BNK_CUST", fromId, "MERGE", "Merged into " + toId);
        utilityService.logAudit("BNK_CUST", toId, "MERGE", "Received merge from " + fromId);
    }

    public void updateKyc(Long custId, String status) {
        Customer cust = getCustomer(custId);
        cust.setKycDt(LocalDateTime.now());
        cust.setUpdDt(LocalDateTime.now());
        cust.setUpdUsr(utilityService.getCurrentUser());
        customerRepository.save(cust);
        utilityService.logAudit("BNK_CUST", custId, "KYC", "KYC updated: " + status);
    }

    public void cipVerify(Long custId) {
        Customer cust = getCustomer(custId);
        boolean pass = true;
        if (cust.getSsnTin() == null) pass = false;
        if (cust.getDob() == null && "IND".equals(cust.getCustTyp())) pass = false;
        if (cust.getAddr1() == null) pass = false;
        if (cust.getFrstNm() == null && cust.getBusNm() == null) pass = false;
        cust.setCipSts(pass ? "VERIFIED" : "FAILED");
        cust.setUpdDt(LocalDateTime.now());
        cust.setUpdUsr(utilityService.getCurrentUser());
        customerRepository.save(cust);
        utilityService.logAudit("BNK_CUST", custId, "CIP",
                "CIP verification: " + (pass ? "PASSED" : "FAILED"));
    }

    public int riskScore(Long custId) {
        int score = 0;
        var accounts = accountRepository.findByCustIdAndStsCd(custId, "ACTIVE");
        if (!accounts.isEmpty()) {
            LocalDateTime earliest = accounts.stream()
                    .map(a -> a.getOpenDt())
                    .filter(d -> d != null)
                    .min(LocalDateTime::compareTo)
                    .orElse(LocalDateTime.now());
            long days = java.time.Duration.between(earliest, LocalDateTime.now()).toDays();
            if (days < 90) score += 20;
            else if (days < 365) score += 10;
        }
        return Math.min(score, 100);
    }

    public void updateRisk(Long custId) {
        int score = riskScore(custId);
        String rtg;
        if (score >= 70) rtg = "HIGH";
        else if (score >= 40) rtg = "MEDIUM";
        else rtg = "LOW";
        Customer cust = getCustomer(custId);
        cust.setRiskRtg(rtg);
        cust.setUpdDt(LocalDateTime.now());
        customerRepository.save(cust);
        utilityService.logAudit("BNK_CUST", custId, "RISK",
                "Risk updated: " + rtg + " (score=" + score + ")");
    }

    public BigDecimal totalDeposits(Long custId) {
        return accountRepository.findByCustIdAndStsCd(custId, "ACTIVE").stream()
                .filter(a -> List.of("DDA", "SAV", "MMA", "CD").contains(a.getAcctTyp()))
                .map(a -> a.getCurBal())
                .reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    public BigDecimal totalLoans(Long custId) {
        return loanRepository.findByCustIdAndStsCd(custId, "ACTIVE").stream()
                .map(l -> l.getCurBal())
                .reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    public void validateCustomer(Customer cust) {
        if ("IND".equals(cust.getCustTyp()) && cust.getFrstNm() == null) {
            throw new BankException(20120, "First name required");
        }
        if ("IND".equals(cust.getCustTyp()) && cust.getLastNm() == null) {
            throw new BankException(20121, "Last name required");
        }
        if (cust.getSsnTin() != null && !utilityService.isValidSsn(cust.getSsnTin())) {
            throw new BankException(20122, "Invalid SSN");
        }
        if (cust.getEmail() != null && !utilityService.isValidEmail(cust.getEmail())) {
            throw new BankException(20123, "Invalid email");
        }
    }

    private String getFieldValue(Customer cust, String field) {
        return switch (field.toLowerCase()) {
            case "frst_nm", "frstnm" -> cust.getFrstNm();
            case "last_nm", "lastnm" -> cust.getLastNm();
            case "email" -> cust.getEmail();
            case "ph_hm", "phhm" -> cust.getPhHm();
            case "ph_wk", "phwk" -> cust.getPhWk();
            case "ph_mb", "phmb" -> cust.getPhMb();
            case "addr_1", "addr1" -> cust.getAddr1();
            case "city" -> cust.getCity();
            case "st_cd", "stcd" -> cust.getStCd();
            case "zip" -> cust.getZip();
            case "risk_rtg", "riskrtg" -> cust.getRiskRtg();
            default -> null;
        };
    }

    private void setFieldValue(Customer cust, String field, String value) {
        switch (field.toLowerCase()) {
            case "frst_nm", "frstnm" -> cust.setFrstNm(value);
            case "last_nm", "lastnm" -> cust.setLastNm(value);
            case "email" -> cust.setEmail(value);
            case "ph_hm", "phhm" -> cust.setPhHm(value);
            case "ph_wk", "phwk" -> cust.setPhWk(value);
            case "ph_mb", "phmb" -> cust.setPhMb(value);
            case "addr_1", "addr1" -> cust.setAddr1(value);
            case "city" -> cust.setCity(value);
            case "st_cd", "stcd" -> cust.setStCd(value);
            case "zip" -> cust.setZip(value);
            case "risk_rtg", "riskrtg" -> cust.setRiskRtg(value);
            default -> throw new BankException(20113, "Unknown field: " + field);
        }
    }
}

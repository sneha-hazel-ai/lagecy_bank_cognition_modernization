package com.legacybank.service;

import com.legacybank.model.*;
import com.legacybank.repository.*;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.*;
import java.util.stream.Collectors;

@Service
public class ReportService {

    private final AccountRepository accountRepository;
    private final TransactionRepository transactionRepository;
    private final LoanRepository loanRepository;
    private final WireRepository wireRepository;
    private final CustomerRepository customerRepository;
    private final FeeTransactionRepository feeTransactionRepository;
    private final AlertRepository alertRepository;
    private final EodLogRepository eodLogRepository;
    private final AuditLogRepository auditLogRepository;
    private final CustomerService customerService;

    public ReportService(AccountRepository accountRepository,
                         TransactionRepository transactionRepository,
                         LoanRepository loanRepository,
                         WireRepository wireRepository,
                         CustomerRepository customerRepository,
                         FeeTransactionRepository feeTransactionRepository,
                         AlertRepository alertRepository,
                         EodLogRepository eodLogRepository,
                         AuditLogRepository auditLogRepository,
                         CustomerService customerService) {
        this.accountRepository = accountRepository;
        this.transactionRepository = transactionRepository;
        this.loanRepository = loanRepository;
        this.wireRepository = wireRepository;
        this.customerRepository = customerRepository;
        this.feeTransactionRepository = feeTransactionRepository;
        this.alertRepository = alertRepository;
        this.eodLogRepository = eodLogRepository;
        this.auditLogRepository = auditLogRepository;
        this.customerService = customerService;
    }

    public Map<String, Object> dailySummary(LocalDate dt) {
        LocalDateTime startOfDay = dt.atStartOfDay();
        LocalDateTime endOfDay = dt.atTime(LocalTime.MAX);
        long txnCount = transactionRepository.countByStsCdAndTxnDtBetween("POSTED", startOfDay, endOfDay);
        long pendingWires = wireRepository.countByStsCd("PENDING");
        long newAlerts = alertRepository.countByStsCd("NEW");

        Map<String, Object> report = new LinkedHashMap<>();
        report.put("date", dt.toString());
        report.put("postedTransactions", txnCount);
        report.put("pendingWires", pendingWires);
        report.put("newAlerts", newAlerts);
        return report;
    }

    public List<Map<String, Object>> branchSummary() {
        List<Map<String, Object>> result = new ArrayList<>();
        List<Account> all = accountRepository.findByStsCdAndAcctTypIn("ACTIVE",
                List.of("DDA", "SAV", "MMA", "CD"));
        Map<Long, List<Account>> byBranch = all.stream()
                .filter(a -> a.getBrId() != null)
                .collect(Collectors.groupingBy(Account::getBrId));

        for (Map.Entry<Long, List<Account>> entry : byBranch.entrySet()) {
            BigDecimal totalBal = entry.getValue().stream()
                    .map(Account::getCurBal)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
            result.add(Map.of(
                    "branchId", entry.getKey(),
                    "accountCount", entry.getValue().size(),
                    "totalBalance", totalBal
            ));
        }
        return result;
    }

    public Map<String, Object> depositSummary() {
        List<Account> accounts = accountRepository.findByStsCdAndAcctTypIn("ACTIVE",
                List.of("DDA", "SAV", "MMA", "CD"));
        Map<String, List<Account>> byType = accounts.stream()
                .collect(Collectors.groupingBy(Account::getAcctTyp));

        Map<String, Object> report = new LinkedHashMap<>();
        for (Map.Entry<String, List<Account>> entry : byType.entrySet()) {
            BigDecimal total = entry.getValue().stream()
                    .map(Account::getCurBal)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
            report.put(entry.getKey(), Map.of(
                    "count", entry.getValue().size(),
                    "totalBalance", total
            ));
        }
        return report;
    }

    public List<Map<String, Object>> loanPortfolio() {
        List<Loan> loans = loanRepository.findByStsCdIn(List.of("ACTIVE", "DELINQUENT"));
        Map<String, List<Loan>> byType = loans.stream()
                .collect(Collectors.groupingBy(Loan::getLoanTyp));

        List<Map<String, Object>> result = new ArrayList<>();
        for (Map.Entry<String, List<Loan>> entry : byType.entrySet()) {
            BigDecimal totalBal = entry.getValue().stream()
                    .map(Loan::getCurBal)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
            BigDecimal totalOrig = entry.getValue().stream()
                    .map(Loan::getOrigAmt)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
            long dlqCount = entry.getValue().stream()
                    .filter(l -> "DELINQUENT".equals(l.getStsCd()))
                    .count();
            result.add(Map.of(
                    "loanType", entry.getKey(),
                    "count", entry.getValue().size(),
                    "totalOriginal", totalOrig,
                    "totalBalance", totalBal,
                    "delinquentCount", dlqCount
            ));
        }
        return result;
    }

    public List<Map<String, Object>> delinquencyReport() {
        List<Loan> loans = loanRepository.findByStsCdIn(List.of("DELINQUENT"));
        List<Map<String, Object>> result = new ArrayList<>();
        for (Loan loan : loans) {
            result.add(Map.of(
                    "loanId", loan.getLoanId(),
                    "loanNo", loan.getLoanNo(),
                    "custId", loan.getCustId(),
                    "loanType", loan.getLoanTyp(),
                    "balance", loan.getCurBal(),
                    "delinquentDays", loan.getDlqDays(),
                    "delinquentAmount", loan.getDlqAmt()
            ));
        }
        return result;
    }

    public List<Map<String, Object>> dormantAccountReport() {
        List<Account> dormant = accountRepository.findPotentiallyDormantAccounts(
                LocalDateTime.now().minusDays(365));
        List<Map<String, Object>> result = new ArrayList<>();
        for (Account acct : dormant) {
            result.add(Map.of(
                    "acctId", acct.getAcctId(),
                    "acctNo", acct.getAcctNo(),
                    "custId", acct.getCustId(),
                    "balance", acct.getCurBal(),
                    "lastTxnDt", acct.getLastTxnDt() != null ? acct.getLastTxnDt().toString() : "N/A",
                    "status", acct.getStsCd()
            ));
        }
        return result;
    }

    public Map<String, Object> customerProfile(Long custId) {
        Customer cust = customerService.getCustomer(custId);
        BigDecimal totalDep = customerService.totalDeposits(custId);
        BigDecimal totalLoan = customerService.totalLoans(custId);

        Map<String, Object> profile = new LinkedHashMap<>();
        profile.put("custId", cust.getCustId());
        profile.put("name", (cust.getFrstNm() != null ? cust.getFrstNm() : "") + " " +
                (cust.getLastNm() != null ? cust.getLastNm() : ""));
        profile.put("type", cust.getCustTyp());
        profile.put("status", cust.getStsCd());
        profile.put("riskRating", cust.getRiskRtg());
        profile.put("cipStatus", cust.getCipSts());
        profile.put("totalDeposits", totalDep);
        profile.put("totalLoans", totalLoan);
        profile.put("totalRelationship", totalDep.add(totalLoan));
        return profile;
    }

    public List<Map<String, Object>> alertReport() {
        List<Alert> alerts = alertRepository.findByStsCd("NEW");
        List<Map<String, Object>> result = new ArrayList<>();
        for (Alert alert : alerts) {
            result.add(Map.of(
                    "alertId", alert.getAlertId(),
                    "type", alert.getAlertTyp(),
                    "level", alert.getAlertLvl(),
                    "message", alert.getAlertMsg(),
                    "createdDate", alert.getCreDt().toString()
            ));
        }
        return result;
    }

    public List<Map<String, Object>> eodStatusReport() {
        List<EodLog> logs = eodLogRepository.findAllByOrderByBusDtDesc();
        List<Map<String, Object>> result = new ArrayList<>();
        for (EodLog eodLog : logs) {
            Map<String, Object> entry = new LinkedHashMap<>();
            entry.put("logId", eodLog.getLogId());
            entry.put("businessDate", eodLog.getBusDt() != null ? eodLog.getBusDt().toString() : null);
            entry.put("status", eodLog.getStsCd());
            entry.put("totalJobs", eodLog.getTotJobs());
            entry.put("failedJobs", eodLog.getFailJobs());
            entry.put("startTime", eodLog.getStrtDt() != null ? eodLog.getStrtDt().toString() : null);
            entry.put("endTime", eodLog.getEndDt() != null ? eodLog.getEndDt().toString() : null);
            result.add(entry);
        }
        return result;
    }
}

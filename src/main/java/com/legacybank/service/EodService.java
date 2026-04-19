package com.legacybank.service;

import com.legacybank.model.*;
import com.legacybank.repository.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

@Service
public class EodService {

    private static final Logger log = LoggerFactory.getLogger(EodService.class);

    private final AccountRepository accountRepository;
    private final AccountHoldRepository accountHoldRepository;
    private final LoanRepository loanRepository;
    private final EodLogRepository eodLogRepository;
    private final AccountService accountService;
    private final LoanService loanService;
    private final FeeService feeService;
    private final CdService cdService;
    private final CustomerService customerService;
    private final GlService glService;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    public EodService(AccountRepository accountRepository,
                      AccountHoldRepository accountHoldRepository,
                      LoanRepository loanRepository,
                      EodLogRepository eodLogRepository,
                      AccountService accountService,
                      LoanService loanService,
                      FeeService feeService,
                      CdService cdService,
                      CustomerService customerService,
                      GlService glService,
                      SequenceService sequenceService,
                      UtilityService utilityService) {
        this.accountRepository = accountRepository;
        this.accountHoldRepository = accountHoldRepository;
        this.loanRepository = loanRepository;
        this.eodLogRepository = eodLogRepository;
        this.accountService = accountService;
        this.loanService = loanService;
        this.feeService = feeService;
        this.cdService = cdService;
        this.customerService = customerService;
        this.glService = glService;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    public Long runEod(LocalDate busDt) {
        long logId = sequenceService.nextEodId();
        EodLog eodLog = new EodLog();
        eodLog.setLogId(logId);
        eodLog.setBusDt(busDt.atStartOfDay());
        eodLog.setStrtDt(LocalDateTime.now());
        eodLog.setStsCd("RUNNING");
        eodLog.setLogTyp("DAILY");
        eodLog.setTotJobs(0);
        eodLog.setFailJobs(0);
        eodLogRepository.save(eodLog);

        int totalJobs = 0;
        int failedJobs = 0;

        totalJobs++;
        try { releaseExpiredHolds(); } catch (Exception e) { failedJobs++; logError(logId, "HOLD_RELEASE", e); }

        totalJobs++;
        try { accrueLoans(); } catch (Exception e) { failedJobs++; logError(logId, "LOAN_ACCRUE", e); }

        totalJobs++;
        try { updateDelinquency(); } catch (Exception e) { failedJobs++; logError(logId, "DLQ_UPDATE", e); }

        totalJobs++;
        try { assessLateFees(); } catch (Exception e) { failedJobs++; logError(logId, "LATE_FEES", e); }

        totalJobs++;
        try { accrueDepositInterest(); } catch (Exception e) { failedJobs++; logError(logId, "DEP_INT", e); }

        totalJobs++;
        try { cdService.batchMaturity(); } catch (Exception e) { failedJobs++; logError(logId, "CD_MATURITY", e); }

        if (busDt.getDayOfMonth() == 1) {
            totalJobs++;
            try { feeService.batchMonthlyFees(); } catch (Exception e) { failedJobs++; logError(logId, "MNTH_FEES", e); }
        }

        totalJobs++;
        try { accountService.batchDormant(); } catch (Exception e) { failedJobs++; logError(logId, "DORMANT", e); }

        totalJobs++;
        try { updateRiskRatings(); } catch (Exception e) { failedJobs++; logError(logId, "RISK", e); }

        eodLog.setEndDt(LocalDateTime.now());
        eodLog.setStsCd(failedJobs == 0 ? "COMPLETED" : "PARTIAL");
        eodLog.setTotJobs(totalJobs);
        eodLog.setFailJobs(failedJobs);
        eodLogRepository.save(eodLog);

        utilityService.logAudit("BNK_EOD", logId, "EOD",
                "EOD completed: jobs=" + totalJobs + " failed=" + failedJobs);
        return logId;
    }

    private void releaseExpiredHolds() {
        List<Account> activeAccounts = accountRepository.findByStsCdAndAcctTypIn(
                "ACTIVE", List.of("DDA", "SAV", "MMA", "CD"));
        for (Account acct : activeAccounts) {
            accountService.releaseExpiredHolds(acct.getAcctId());
        }
    }

    private void accrueLoans() {
        List<Loan> loans = loanRepository.findActiveAndDelinquent();
        for (Loan loan : loans) {
            loanService.accrueInterest(loan.getLoanId());
        }
    }

    private void updateDelinquency() {
        List<Loan> loans = loanRepository.findActiveAndDelinquent();
        for (Loan loan : loans) {
            loanService.delinquencyUpdate(loan.getLoanId());
        }
    }

    private void assessLateFees() {
        List<Loan> dlqLoans = loanRepository.findDelinquentForLateFees();
        for (Loan loan : dlqLoans) {
            loanService.assessLateFee(loan.getLoanId());
        }
    }

    private void accrueDepositInterest() {
        List<Account> accounts = accountRepository.findActiveInterestBearingAccounts();
        for (Account acct : accounts) {
            if (acct.getIntRt() != null && acct.getIntRt().compareTo(BigDecimal.ZERO) > 0) {
                BigDecimal dailyRate = acct.getIntRt().divide(new BigDecimal("36500"), 10, RoundingMode.HALF_UP);
                BigDecimal dailyInt = acct.getCurBal().multiply(dailyRate).setScale(2, RoundingMode.HALF_UP);
                acct.setIntAccrued(acct.getIntAccrued().add(dailyInt));
                acct.setUpdDt(LocalDateTime.now());
                accountRepository.save(acct);
            }
        }
    }

    private void updateRiskRatings() {
        List<Account> accounts = accountRepository.findByStsCdAndAcctTypIn(
                "ACTIVE", List.of("DDA", "SAV"));
        accounts.stream()
                .map(Account::getCustId)
                .distinct()
                .forEach(custId -> {
                    try { customerService.updateRisk(custId); } catch (Exception ignored) {}
                });
    }

    private void logError(Long logId, String step, Exception e) {
        log.error("EOD step {} failed: {}", step, e.getMessage());
        utilityService.logAudit("BNK_EOD", logId, "ERROR",
                "Step " + step + " failed: " + e.getMessage());
    }
}

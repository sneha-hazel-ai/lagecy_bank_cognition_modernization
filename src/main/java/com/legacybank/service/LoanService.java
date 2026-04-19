package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.*;
import com.legacybank.repository.*;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.MathContext;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

@Service
public class LoanService {

    private final LoanRepository loanRepository;
    private final LoanPaymentRepository loanPaymentRepository;
    private final AccountRepository accountRepository;
    private final ProductRepository productRepository;
    private final CustomerService customerService;
    private final AccountService accountService;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    public LoanService(LoanRepository loanRepository,
                       LoanPaymentRepository loanPaymentRepository,
                       AccountRepository accountRepository,
                       ProductRepository productRepository,
                       CustomerService customerService,
                       AccountService accountService,
                       SequenceService sequenceService,
                       UtilityService utilityService) {
        this.loanRepository = loanRepository;
        this.loanPaymentRepository = loanPaymentRepository;
        this.accountRepository = accountRepository;
        this.productRepository = productRepository;
        this.customerService = customerService;
        this.accountService = accountService;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    public Long originate(Long custId, String loanTyp, BigDecimal amt, BigDecimal intRt,
                          Integer termMths, String collDesc, BigDecimal collVal, Long brId) {
        Customer cust = customerService.getCustomer(custId);
        if (!"ACTIVE".equals(cust.getStsCd())) {
            throw new BankException(20401, "Customer not active");
        }
        if (!List.of("PERS", "AUTO", "MORT", "HELOC", "BUS", "LOC").contains(loanTyp)) {
            throw new BankException(20402, "Invalid loan type: " + loanTyp);
        }
        if (amt.compareTo(BigDecimal.ZERO) <= 0) {
            throw new BankException(20403, "Loan amount must be positive");
        }
        if (intRt.compareTo(BigDecimal.ZERO) <= 0 || intRt.compareTo(new BigDecimal("30")) > 0) {
            throw new BankException(20404, "Interest rate must be between 0 and 30%");
        }
        if ("MORT".equals(loanTyp) && collVal != null && collVal.compareTo(BigDecimal.ZERO) > 0) {
            BigDecimal ltv = amt.divide(collVal, 4, RoundingMode.HALF_UP).multiply(new BigDecimal("100"));
            if (ltv.compareTo(new BigDecimal("97")) > 0) {
                throw new BankException(20405, "LTV " + ltv + "% exceeds 97% max");
            }
        }

        long loanId = sequenceService.nextLoanId();
        String loanNo = utilityService.generateAccountNo("LOAN");
        BigDecimal pmtAmt = calcPayment(amt, intRt, termMths);

        Loan loan = new Loan();
        loan.setLoanId(loanId);
        loan.setLoanNo(loanNo);
        loan.setCustId(custId);
        loan.setLoanTyp(loanTyp);
        loan.setOrigAmt(amt);
        loan.setCurBal(amt);
        loan.setIntRt(intRt);
        loan.setTermMths(termMths);
        loan.setPmtAmt(pmtAmt);
        loan.setPmtFreq("MONTHLY");
        loan.setOrigDt(LocalDateTime.now());
        loan.setMatDt(LocalDateTime.now().plusMonths(termMths));
        loan.setNextPmtDt(LocalDateTime.now().plusMonths(1));
        loan.setDlqDays(0);
        loan.setDlqAmt(BigDecimal.ZERO);
        loan.setStsCd("PENDING");
        loan.setCollDesc(collDesc);
        loan.setCollVal(collVal);
        loan.setIntAccrued(BigDecimal.ZERO);
        loan.setYtdInt(BigDecimal.ZERO);
        loan.setBrId(brId != null ? brId : utilityService.getCurrentBranch());
        loan.setCreDt(LocalDateTime.now());
        loan.setCreUsr(utilityService.getCurrentUser());

        loanRepository.save(loan);
        utilityService.logAudit("BNK_LOAN", loanId, "ORIGINATE",
                "Loan originated: " + loanNo + " amt=" + amt + " rate=" + intRt);
        return loanId;
    }

    public void fund(Long loanId) {
        Loan loan = getLoan(loanId);
        if (!"PENDING".equals(loan.getStsCd())) {
            throw new BankException(20406, "Loan not in PENDING status");
        }

        Product loanProd = productRepository.findFirstByProdTypAndIsActive("LOAN", "Y")
                .orElseThrow(() -> new BankException(20407, "No active loan product found"));

        Long acctId = accountService.openAccount(loan.getCustId(), loanProd.getProdId(),
                "DDA", loan.getOrigAmt(), loan.getBrId());

        loan.setAcctId(acctId);
        loan.setStsCd("ACTIVE");
        loan.setUpdDt(LocalDateTime.now());
        loan.setUpdUsr(utilityService.getCurrentUser());
        loanRepository.save(loan);

        utilityService.logAudit("BNK_LOAN", loanId, "FUND",
                "Loan funded, acct=" + acctId + " amt=" + loan.getOrigAmt());
    }

    public BigDecimal calcPayment(BigDecimal principal, BigDecimal annualRate, Integer termMths) {
        if (termMths == null || termMths <= 0) return principal;
        BigDecimal monthlyRate = annualRate.divide(new BigDecimal("1200"), 10, RoundingMode.HALF_UP);
        if (monthlyRate.compareTo(BigDecimal.ZERO) == 0) {
            return principal.divide(new BigDecimal(termMths), 2, RoundingMode.HALF_UP);
        }
        BigDecimal onePlusR = BigDecimal.ONE.add(monthlyRate);
        double pow = Math.pow(onePlusR.doubleValue(), termMths);
        BigDecimal powBd = BigDecimal.valueOf(pow);
        BigDecimal numerator = principal.multiply(monthlyRate).multiply(powBd);
        BigDecimal denominator = powBd.subtract(BigDecimal.ONE);
        return numerator.divide(denominator, 2, RoundingMode.HALF_UP);
    }

    public List<Map<String, Object>> generateAmortization(Long loanId) {
        Loan loan = getLoan(loanId);
        BigDecimal bal = loan.getOrigAmt();
        BigDecimal monthlyRate = loan.getIntRt().divide(new BigDecimal("1200"), 10, RoundingMode.HALF_UP);
        BigDecimal pmt = loan.getPmtAmt();
        List<Map<String, Object>> schedule = new ArrayList<>();
        LocalDateTime pmtDt = loan.getOrigDt().plusMonths(1);

        for (int i = 1; i <= loan.getTermMths() && bal.compareTo(BigDecimal.ZERO) > 0; i++) {
            BigDecimal intAmt = bal.multiply(monthlyRate).setScale(2, RoundingMode.HALF_UP);
            BigDecimal prinAmt = pmt.subtract(intAmt);
            if (prinAmt.compareTo(bal) > 0) {
                prinAmt = bal;
                pmt = prinAmt.add(intAmt);
            }
            bal = bal.subtract(prinAmt);
            if (bal.compareTo(new BigDecimal("0.01")) < 0) bal = BigDecimal.ZERO;

            schedule.add(Map.of(
                    "pmtNo", i,
                    "pmtDt", pmtDt.toString(),
                    "pmtAmt", pmt,
                    "prinAmt", prinAmt,
                    "intAmt", intAmt,
                    "balance", bal
            ));
            pmtDt = pmtDt.plusMonths(1);
        }
        return schedule;
    }

    public void applyPayment(Long loanId, BigDecimal pmtAmt, boolean extraPrin) {
        Loan loan = getLoan(loanId);
        if (!List.of("ACTIVE", "DELINQUENT").contains(loan.getStsCd())) {
            throw new BankException(20408, "Loan not active");
        }

        BigDecimal monthlyRate = loan.getIntRt().divide(new BigDecimal("1200"), 10, RoundingMode.HALF_UP);
        BigDecimal intAmt = loan.getCurBal().multiply(monthlyRate).setScale(2, RoundingMode.HALF_UP);
        intAmt = intAmt.add(loan.getIntAccrued());

        BigDecimal prinAmt;
        if (extraPrin) {
            prinAmt = pmtAmt;
            intAmt = BigDecimal.ZERO;
        } else {
            prinAmt = pmtAmt.subtract(intAmt);
            if (prinAmt.compareTo(BigDecimal.ZERO) < 0) {
                intAmt = pmtAmt;
                prinAmt = BigDecimal.ZERO;
            }
        }

        long pmtId = sequenceService.nextPmtId();
        LoanPayment pmt = new LoanPayment();
        pmt.setPmtId(pmtId);
        pmt.setLoanId(loanId);
        pmt.setPmtDt(LocalDateTime.now());
        pmt.setPmtAmt(pmtAmt);
        pmt.setPrinAmt(prinAmt);
        pmt.setIntAmt(intAmt);
        pmt.setStsCd("POSTED");
        pmt.setCreDt(LocalDateTime.now());
        pmt.setCreUsr(utilityService.getCurrentUser());
        loanPaymentRepository.save(pmt);

        loan.setCurBal(loan.getCurBal().subtract(prinAmt).max(BigDecimal.ZERO));
        loan.setIntAccrued(BigDecimal.ZERO);
        loan.setYtdInt(loan.getYtdInt().add(intAmt));
        loan.setLastPmtDt(LocalDateTime.now());
        loan.setLastPmtAmt(pmtAmt);
        loan.setNextPmtDt(loan.getNextPmtDt().plusMonths(1));
        if (loan.getDlqDays() > 0) {
            loan.setDlqDays(0);
            loan.setDlqAmt(BigDecimal.ZERO);
            loan.setStsCd("ACTIVE");
        }
        if (loan.getCurBal().compareTo(BigDecimal.ZERO) <= 0) {
            loan.setStsCd("PAID_OFF");
            loan.setCurBal(BigDecimal.ZERO);
        }
        loan.setUpdDt(LocalDateTime.now());
        loan.setUpdUsr(utilityService.getCurrentUser());
        loanRepository.save(loan);

        utilityService.logAudit("BNK_LOAN", loanId, "PAYMENT",
                "Payment: " + pmtAmt + " prin=" + prinAmt + " int=" + intAmt + " bal=" + loan.getCurBal());
    }

    public BigDecimal payoffAmount(Long loanId) {
        Loan loan = getLoan(loanId);
        BigDecimal dailyRate = loan.getIntRt().divide(new BigDecimal("36500"), 10, RoundingMode.HALF_UP);
        BigDecimal perDiem = loan.getCurBal().multiply(dailyRate).setScale(2, RoundingMode.HALF_UP);
        return loan.getCurBal().add(loan.getIntAccrued()).add(perDiem.multiply(new BigDecimal("3")));
    }

    public void accrueInterest(Long loanId) {
        Loan loan = getLoan(loanId);
        if (!List.of("ACTIVE", "DELINQUENT").contains(loan.getStsCd())) return;
        BigDecimal dailyRate = loan.getIntRt().divide(new BigDecimal("36500"), 10, RoundingMode.HALF_UP);
        BigDecimal dailyInt = loan.getCurBal().multiply(dailyRate).setScale(2, RoundingMode.HALF_UP);
        loan.setIntAccrued(loan.getIntAccrued().add(dailyInt));
        loan.setUpdDt(LocalDateTime.now());
        loanRepository.save(loan);
    }

    public void delinquencyUpdate(Long loanId) {
        Loan loan = getLoan(loanId);
        if (!"ACTIVE".equals(loan.getStsCd()) && !"DELINQUENT".equals(loan.getStsCd())) return;
        if (loan.getNextPmtDt() != null && loan.getNextPmtDt().isBefore(LocalDateTime.now())) {
            long days = ChronoUnit.DAYS.between(loan.getNextPmtDt(), LocalDateTime.now());
            loan.setDlqDays((int) days);
            loan.setDlqAmt(loan.getPmtAmt());
            if (days > 0) {
                loan.setStsCd("DELINQUENT");
                String lvl = days >= 90 ? "CRITICAL" : days >= 60 ? "HIGH" : days >= 30 ? "MEDIUM" : "LOW";
                utilityService.generateAlert("DLQ", lvl,
                        "Loan " + loanId + " delinquent " + days + " days", "LOAN", loanId);
            }
            loan.setUpdDt(LocalDateTime.now());
            loanRepository.save(loan);
        }
    }

    public void assessLateFee(Long loanId) {
        Loan loan = getLoan(loanId);
        if (loan.getDlqDays() == null || loan.getDlqDays() < 15) return;
        BigDecimal fee = loan.getPmtAmt().multiply(new BigDecimal("0.05")).setScale(2, RoundingMode.HALF_UP);
        BigDecimal maxFee = new BigDecimal("50");
        if (fee.compareTo(maxFee) > 0) fee = maxFee;

        long pmtId = sequenceService.nextPmtId();
        LoanPayment latePmt = new LoanPayment();
        latePmt.setPmtId(pmtId);
        latePmt.setLoanId(loanId);
        latePmt.setPmtDt(LocalDateTime.now());
        latePmt.setPmtAmt(BigDecimal.ZERO);
        latePmt.setPrinAmt(BigDecimal.ZERO);
        latePmt.setIntAmt(BigDecimal.ZERO);
        latePmt.setLateFee(fee);
        latePmt.setStsCd("POSTED");
        latePmt.setCreDt(LocalDateTime.now());
        loanPaymentRepository.save(latePmt);

        loan.setCurBal(loan.getCurBal().add(fee));
        loan.setUpdDt(LocalDateTime.now());
        loanRepository.save(loan);

        utilityService.logAudit("BNK_LOAN", loanId, "LATE_FEE", "Late fee: " + fee);
    }

    public Loan getLoan(Long loanId) {
        return loanRepository.findById(loanId)
                .orElseThrow(() -> new BankException(20410, "Loan not found: " + loanId));
    }
}

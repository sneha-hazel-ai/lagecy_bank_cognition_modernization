package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.Account;
import com.legacybank.model.CertificateOfDeposit;
import com.legacybank.model.Transaction;
import com.legacybank.repository.AccountRepository;
import com.legacybank.repository.CertificateOfDepositRepository;
import com.legacybank.repository.TransactionRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.util.List;

@Service
public class CdService {

    private final CertificateOfDepositRepository cdRepository;
    private final AccountRepository accountRepository;
    private final TransactionRepository transactionRepository;
    private final AccountService accountService;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    private static final List<Integer> VALID_TERMS = List.of(3, 6, 9, 12, 18, 24, 36, 48, 60);

    public CdService(CertificateOfDepositRepository cdRepository,
                     AccountRepository accountRepository,
                     TransactionRepository transactionRepository,
                     AccountService accountService,
                     SequenceService sequenceService,
                     UtilityService utilityService) {
        this.cdRepository = cdRepository;
        this.accountRepository = accountRepository;
        this.transactionRepository = transactionRepository;
        this.accountService = accountService;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    public Long openCd(Long acctId, BigDecimal principal, BigDecimal intRt, Integer termMths, String renewTyp) {
        if (!VALID_TERMS.contains(termMths)) {
            throw new BankException(20901, "Invalid CD term. Valid terms: " + VALID_TERMS);
        }
        if (principal.compareTo(new BigDecimal("1000")) < 0) {
            throw new BankException(20902, "Minimum CD amount is $1,000");
        }

        Account acct = accountService.getAccount(acctId);
        if (!"CD".equals(acct.getAcctTyp())) {
            throw new BankException(20903, "Account must be CD type");
        }

        BigDecimal penaltyRt;
        if (termMths <= 6) penaltyRt = new BigDecimal("3");
        else if (termMths <= 12) penaltyRt = new BigDecimal("6");
        else penaltyRt = new BigDecimal("12");

        long cdId = sequenceService.nextCdId();
        CertificateOfDeposit cd = new CertificateOfDeposit();
        cd.setCdId(cdId);
        cd.setAcctId(acctId);
        cd.setPrinAmt(principal);
        cd.setIntRt(intRt);
        cd.setTermMths(termMths);
        cd.setMatDt(LocalDateTime.now().plusMonths(termMths));
        cd.setRenewTyp(renewTyp != null ? renewTyp : "AUTO");
        cd.setPenaltyRt(penaltyRt);
        cd.setStsCd("ACTIVE");
        cdRepository.save(cd);

        acct.setIntRt(intRt);
        acct.setCurBal(principal);
        acct.setAvlBal(BigDecimal.ZERO);
        acct.setUpdDt(LocalDateTime.now());
        accountRepository.save(acct);

        utilityService.logAudit("BNK_CD", cdId, "OPEN",
                "CD opened: " + principal + " rate=" + intRt + " term=" + termMths);
        return cdId;
    }

    public void earlyWithdraw(Long cdId) {
        CertificateOfDeposit cd = getCd(cdId);
        if (!"ACTIVE".equals(cd.getStsCd())) {
            throw new BankException(20904, "CD not active");
        }

        Account acct = accountService.getAccount(cd.getAcctId());
        BigDecimal penaltyMonths = cd.getPenaltyRt();
        BigDecimal monthlyRate = cd.getIntRt().divide(new BigDecimal("1200"), 10, RoundingMode.HALF_UP);
        BigDecimal penalty = cd.getPrinAmt().multiply(monthlyRate).multiply(penaltyMonths)
                .setScale(2, RoundingMode.HALF_UP);

        BigDecimal payout = acct.getCurBal().subtract(penalty);
        if (payout.compareTo(BigDecimal.ZERO) < 0) payout = BigDecimal.ZERO;

        Transaction txn = new Transaction();
        txn.setTxnId(sequenceService.nextTxnId());
        txn.setAcctId(cd.getAcctId());
        txn.setTxnTyp("CD_PENALTY");
        txn.setTxnAmt(penalty.negate());
        txn.setTxnDt(LocalDateTime.now());
        txn.setPostDt(LocalDateTime.now());
        txn.setEffDt(LocalDateTime.now());
        txn.setDescr("Early withdrawal penalty");
        txn.setStsCd("POSTED");
        transactionRepository.save(txn);

        acct.setCurBal(payout);
        acct.setAvlBal(payout);
        acct.setUpdDt(LocalDateTime.now());
        accountRepository.save(acct);

        cd.setStsCd("BROKEN");
        cdRepository.save(cd);

        utilityService.logAudit("BNK_CD", cdId, "EARLY_WD",
                "Early withdrawal, penalty=" + penalty);
    }

    public void renew(Long cdId) {
        CertificateOfDeposit cd = getCd(cdId);
        Account acct = accountService.getAccount(cd.getAcctId());

        BigDecimal newPrincipal = acct.getCurBal();
        cd.setPrinAmt(newPrincipal);
        cd.setMatDt(LocalDateTime.now().plusMonths(cd.getTermMths()));
        cd.setStsCd("ACTIVE");
        cdRepository.save(cd);

        acct.setCurBal(newPrincipal);
        acct.setAvlBal(BigDecimal.ZERO);
        acct.setIntAccrued(BigDecimal.ZERO);
        acct.setUpdDt(LocalDateTime.now());
        accountRepository.save(acct);

        utilityService.logAudit("BNK_CD", cdId, "RENEW",
                "CD renewed: " + newPrincipal + " term=" + cd.getTermMths());
    }

    public void batchMaturity() {
        List<CertificateOfDeposit> mature = cdRepository.findMatureCds(LocalDateTime.now());
        int cnt = 0;
        for (CertificateOfDeposit cd : mature) {
            Account acct = accountService.getAccount(cd.getAcctId());
            BigDecimal interest = acct.getIntAccrued();

            Transaction txn = new Transaction();
            txn.setTxnId(sequenceService.nextTxnId());
            txn.setAcctId(cd.getAcctId());
            txn.setTxnTyp("CD_INT");
            txn.setTxnAmt(interest);
            txn.setTxnDt(LocalDateTime.now());
            txn.setPostDt(LocalDateTime.now());
            txn.setEffDt(LocalDateTime.now());
            txn.setDescr("CD maturity interest");
            txn.setStsCd("POSTED");
            transactionRepository.save(txn);

            acct.setCurBal(acct.getCurBal().add(interest));
            acct.setIntAccrued(BigDecimal.ZERO);
            accountRepository.save(acct);

            if ("AUTO".equals(cd.getRenewTyp())) {
                renew(cd.getCdId());
            } else {
                cd.setStsCd("MATURED");
                cdRepository.save(cd);
                acct.setAvlBal(acct.getCurBal());
                accountRepository.save(acct);
            }
            cnt++;
        }
        utilityService.logAudit("BNK_CD", null, "MATURITY_BATCH",
                "CD maturity processed: " + cnt + " CDs");
    }

    public CertificateOfDeposit getCd(Long cdId) {
        return cdRepository.findById(cdId)
                .orElseThrow(() -> new BankException(20910, "CD not found: " + cdId));
    }
}

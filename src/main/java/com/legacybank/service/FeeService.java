package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.*;
import com.legacybank.repository.*;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

@Service
public class FeeService {

    private final FeeTransactionRepository feeTransactionRepository;
    private final AccountRepository accountRepository;
    private final TransactionRepository transactionRepository;
    private final LoanRepository loanRepository;
    private final AccountService accountService;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    public FeeService(FeeTransactionRepository feeTransactionRepository,
                      AccountRepository accountRepository,
                      TransactionRepository transactionRepository,
                      LoanRepository loanRepository,
                      AccountService accountService,
                      SequenceService sequenceService,
                      UtilityService utilityService) {
        this.feeTransactionRepository = feeTransactionRepository;
        this.accountRepository = accountRepository;
        this.transactionRepository = transactionRepository;
        this.loanRepository = loanRepository;
        this.accountService = accountService;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    public Long assessFee(Long acctId, String feeTyp, BigDecimal feeAmt, Long refId) {
        Account acct = accountService.getAccount(acctId);
        if ("CLOSED".equals(acct.getStsCd())) {
            throw new BankException(20701, "Cannot assess fee on closed account");
        }

        boolean waivable = checkWaiver(acctId, feeTyp);
        long feeId = sequenceService.nextFeeId();
        FeeTransaction fee = new FeeTransaction();
        fee.setFeeId(feeId);
        fee.setAcctId(acctId);
        fee.setFeeTyp(feeTyp);
        fee.setFeeAmt(feeAmt);
        fee.setFeeDt(LocalDateTime.now());
        fee.setWaived(waivable ? "Y" : "N");
        fee.setRefId(refId);
        feeTransactionRepository.save(fee);

        if (!waivable) {
            Transaction txn = new Transaction();
            txn.setTxnId(sequenceService.nextTxnId());
            txn.setAcctId(acctId);
            txn.setTxnTyp("FEE");
            txn.setTxnAmt(feeAmt.negate());
            txn.setTxnDt(LocalDateTime.now());
            txn.setPostDt(LocalDateTime.now());
            txn.setEffDt(LocalDateTime.now());
            txn.setDescr(feeTyp + " fee");
            txn.setStsCd("POSTED");
            transactionRepository.save(txn);
            accountService.updateBalance(acctId, feeAmt.negate(), "FEE");
        }

        return feeId;
    }

    public boolean checkWaiver(Long acctId, String feeTyp) {
        Account acct = accountService.getAccount(acctId);
        if ("MNTH_FEE".equals(feeTyp)) {
            if (acct.getCurBal().compareTo(new BigDecimal("5000")) >= 0) return true;
            long loanCnt = loanRepository.countByCustIdAndStsCd(acct.getCustId(), "ACTIVE");
            if (loanCnt > 0) return true;
        }
        return false;
    }

    public void waiveFee(Long feeId, String reason) {
        FeeTransaction fee = feeTransactionRepository.findById(feeId)
                .orElseThrow(() -> new BankException(20702, "Fee not found"));
        if ("Y".equals(fee.getWaived())) {
            throw new BankException(20703, "Fee already waived");
        }
        fee.setWaived("Y");
        feeTransactionRepository.save(fee);
        accountService.updateBalance(fee.getAcctId(), fee.getFeeAmt(), "FEE_WAIVER");
        utilityService.logAudit("BNK_FEE", feeId, "WAIVE", "Fee waived: " + reason);
    }

    public void refundFee(Long feeId) {
        FeeTransaction fee = feeTransactionRepository.findById(feeId)
                .orElseThrow(() -> new BankException(20704, "Fee not found"));

        Transaction txn = new Transaction();
        txn.setTxnId(sequenceService.nextTxnId());
        txn.setAcctId(fee.getAcctId());
        txn.setTxnTyp("FEE_REF");
        txn.setTxnAmt(fee.getFeeAmt());
        txn.setTxnDt(LocalDateTime.now());
        txn.setPostDt(LocalDateTime.now());
        txn.setEffDt(LocalDateTime.now());
        txn.setDescr("Fee refund: " + fee.getFeeTyp());
        txn.setStsCd("POSTED");
        txn.setRefNo("REF" + feeId);
        transactionRepository.save(txn);

        accountService.updateBalance(fee.getAcctId(), fee.getFeeAmt(), "FEE_REF");
        fee.setWaived("R");
        feeTransactionRepository.save(fee);
        utilityService.logAudit("BNK_FEE", feeId, "REFUND", "Fee refunded: " + fee.getFeeAmt());
    }

    public void batchMonthlyFees() {
        List<Account> accounts = accountRepository.findByStsCdAndAcctTypIn("ACTIVE", List.of("DDA", "SAV", "MMA"));
        int cnt = 0;
        for (Account acct : accounts) {
            assessFee(acct.getAcctId(), "MNTH_FEE", new BigDecimal("12"), null);
            cnt++;
        }
        utilityService.logAudit("BNK_FEE", null, "BATCH_MNTH",
                "Monthly fees processed: " + cnt + " accounts");
    }

    public void batchOdCleanup() {
        List<Account> overdrawn = accountRepository
                .findExtendedOverdraftAccounts(LocalDateTime.now().minusDays(45));
        int cnt = 0;
        for (Account acct : overdrawn) {
            if (acct.getCurBal().compareTo(new BigDecimal("-25")) > 0) {
                assessFee(acct.getAcctId(), "OD_WRITEOFF", acct.getCurBal().abs(), null);
                acct.setCurBal(BigDecimal.ZERO);
                acct.setAvlBal(BigDecimal.ZERO);
                acct.setUpdDt(LocalDateTime.now());
                accountRepository.save(acct);
                cnt++;
            }
        }
        utilityService.logAudit("BNK_FEE", null, "OD_CLEANUP",
                "OD cleanup: " + cnt + " accounts");
    }

    public void batchNsfProcess() {
        List<Transaction> pending = transactionRepository
                .findPendingNegativeBeforeDate(LocalDateTime.now().minusDays(1));
        int cnt = 0;
        for (Transaction txn : pending) {
            Account acct = accountService.getAccount(txn.getAcctId());
            if (acct.getAvlBal().compareTo(txn.getTxnAmt().abs()) < 0) {
                txn.setStsCd("NSF");
                transactionRepository.save(txn);
                assessFee(txn.getAcctId(), "NSF", new BigDecimal("35"), txn.getTxnId());
                cnt++;
            }
        }
        utilityService.logAudit("BNK_FEE", null, "NSF_BATCH",
                "NSF processed: " + cnt + " items");
    }
}

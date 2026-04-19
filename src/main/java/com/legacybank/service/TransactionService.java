package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.Account;
import com.legacybank.model.Transaction;
import com.legacybank.repository.AccountRepository;
import com.legacybank.repository.TransactionRepository;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.List;

@Service
public class TransactionService {

    private final TransactionRepository transactionRepository;
    private final AccountRepository accountRepository;
    private final AccountService accountService;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    public TransactionService(TransactionRepository transactionRepository,
                              AccountRepository accountRepository,
                              AccountService accountService,
                              SequenceService sequenceService,
                              UtilityService utilityService) {
        this.transactionRepository = transactionRepository;
        this.accountRepository = accountRepository;
        this.accountService = accountService;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    private Long createTransaction(Long acctId, String typ, BigDecimal amt,
                                   String descr, String ref, boolean post) {
        Account acct = accountService.getAccount(acctId);
        if (!List.of("ACTIVE", "DORMANT").contains(acct.getStsCd())) {
            throw new BankException(20301, "Account not active. Status=" + acct.getStsCd());
        }
        if ("FROZEN".equals(acct.getStsCd()) && !List.of("INT", "FEE").contains(typ)) {
            throw new BankException(20302, "Account is frozen");
        }

        LocalDate today = LocalDate.now();
        LocalDate effDt = utilityService.isBusinessDay(today) ? today : utilityService.nextBusinessDay(today);

        long txnId = sequenceService.nextTxnId();
        Transaction txn = new Transaction();
        txn.setTxnId(txnId);
        txn.setAcctId(acctId);
        txn.setTxnTyp(typ);
        txn.setTxnAmt(amt);
        txn.setTxnDt(LocalDateTime.now());
        txn.setPostDt(post ? LocalDateTime.now() : null);
        txn.setEffDt(effDt.atStartOfDay());
        txn.setRefNo(ref);
        txn.setDescr(descr != null && descr.length() > 200 ? descr.substring(0, 200) : descr);
        txn.setStsCd(post ? "POSTED" : "PENDING");
        txn.setBrId(utilityService.getCurrentBranch());
        txn.setUsrId(utilityService.getCurrentUser());
        transactionRepository.save(txn);

        if (post) {
            accountService.updateBalance(acctId, amt, typ);
        }

        if (amt.abs().compareTo(new BigDecimal("10000")) >= 0 &&
                List.of("CASH_DEP", "CASH_WD", "DEP", "WD").contains(typ)) {
            ctrCheck(acctId, amt.abs(), typ);
        }

        return txnId;
    }

    public Long deposit(Long acctId, BigDecimal amt, String descr, String ref) {
        if (amt.compareTo(BigDecimal.ZERO) <= 0) {
            throw new BankException(20303, "Deposit amount must be positive");
        }
        return createTransaction(acctId, "DEP", amt, descr != null ? descr : "Deposit", ref, true);
    }

    public Long withdraw(Long acctId, BigDecimal amt, String descr) {
        if (amt.compareTo(BigDecimal.ZERO) <= 0) {
            throw new BankException(20304, "Withdrawal amount must be positive");
        }
        return createTransaction(acctId, "WD", amt.negate(), descr != null ? descr : "Withdrawal", null, true);
    }

    public Long transfer(Long fromAcct, Long toAcct, BigDecimal amt, String descr) {
        if (amt.compareTo(BigDecimal.ZERO) <= 0) {
            throw new BankException(20305, "Transfer amount must be positive");
        }
        if (fromAcct.equals(toAcct)) {
            throw new BankException(20306, "Cannot transfer to same account");
        }
        String ref = "XFER" + LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMddHHmmss"));
        Long fromTxn = createTransaction(fromAcct, "XFER_OUT", amt.negate(),
                descr != null ? descr : "Transfer out", ref, true);
        createTransaction(toAcct, "XFER_IN", amt,
                descr != null ? descr : "Transfer in", ref, true);
        utilityService.logAudit("BNK_TXN", fromTxn, "TRANSFER",
                "From " + fromAcct + " to " + toAcct + " amt=" + amt);
        return fromTxn;
    }

    public Long checkDeposit(Long acctId, BigDecimal amt, String chkNo, String drawnOn) {
        if (amt.compareTo(BigDecimal.ZERO) <= 0) {
            throw new BankException(20307, "Check amount must be positive");
        }
        Long txnId = createTransaction(acctId, "CHK_DEP", amt, "Check deposit #" + chkNo, chkNo, true);

        int holdDays;
        if (amt.compareTo(new BigDecimal("5525")) > 0) {
            holdDays = 7;
        } else if (amt.compareTo(new BigDecimal("225")) > 0) {
            holdDays = 2;
        } else {
            holdDays = 0;
        }

        if (holdDays > 0 && amt.compareTo(new BigDecimal("225")) > 0) {
            BigDecimal holdAmt = amt.subtract(new BigDecimal("225"));
            accountService.addHold(acctId, holdAmt, "CHK_HOLD", holdDays, "Check hold - Reg CC");
        }

        return txnId;
    }

    public Long cashDeposit(Long acctId, BigDecimal amt) {
        if (amt.compareTo(BigDecimal.ZERO) <= 0) {
            throw new BankException(20308, "Cash amount must be positive");
        }
        return createTransaction(acctId, "CASH_DEP", amt, "Cash deposit", null, true);
    }

    public void voidTransaction(Long txnId, String reason) {
        Transaction txn = transactionRepository.findById(txnId)
                .orElseThrow(() -> new BankException(20311, "Transaction not found"));

        if (!"POSTED".equals(txn.getStsCd())) {
            throw new BankException(20309, "Can only void posted transactions");
        }
        if (txn.getTxnDt().toLocalDate().isBefore(LocalDate.now())) {
            throw new BankException(20310, "Can only void same-day transactions");
        }

        txn.setStsCd("VOID");
        txn.setDescr(txn.getDescr() + " [VOID: " + reason + "]");
        transactionRepository.save(txn);

        accountService.updateBalance(txn.getAcctId(), txn.getTxnAmt().negate(), "VOID");
        utilityService.logAudit("BNK_TXN", txnId, "VOID",
                "Voided: " + reason + " amt=" + txn.getTxnAmt());
    }

    public void reverseTransaction(Long txnId, String reason) {
        Transaction txn = transactionRepository.findById(txnId)
                .orElseThrow(() -> new BankException(20313, "Transaction not found"));

        if (!"POSTED".equals(txn.getStsCd())) {
            throw new BankException(20312, "Can only reverse posted transactions");
        }

        Long revId = createTransaction(txn.getAcctId(), "REV_" + txn.getTxnTyp(),
                txn.getTxnAmt().negate(),
                "Reversal of txn " + txnId + ": " + reason,
                "REV" + txnId, true);

        txn.setStsCd("REVERSED");
        transactionRepository.save(txn);

        utilityService.logAudit("BNK_TXN", txnId, "REVERSE",
                "Reversed: " + reason + " rev_txn=" + revId);
    }

    public List<Transaction> searchTransactions(Long acctId, String typ,
                                                 LocalDateTime fromDt, LocalDateTime toDt,
                                                 BigDecimal minAmt, BigDecimal maxAmt) {
        List<Transaction> all = transactionRepository.findByAcctIdOrderByTxnDtDescTxnIdDesc(acctId);
        return all.stream()
                .filter(t -> typ == null || typ.equals(t.getTxnTyp()))
                .filter(t -> fromDt == null || !t.getTxnDt().isBefore(fromDt))
                .filter(t -> toDt == null || !t.getTxnDt().isAfter(toDt))
                .filter(t -> minAmt == null || t.getTxnAmt().abs().compareTo(minAmt) >= 0)
                .filter(t -> maxAmt == null || t.getTxnAmt().abs().compareTo(maxAmt) <= 0)
                .toList();
    }

    public void ctrCheck(Long acctId, BigDecimal amt, String typ) {
        Account acct = accountService.getAccount(acctId);
        Long custId = acct.getCustId();

        LocalDateTime startOfDay = LocalDate.now().atStartOfDay();
        LocalDateTime endOfDay = LocalDate.now().atTime(LocalTime.MAX);

        List<Account> custAccts = accountRepository.findByCustIdAndStsCd(custId, "ACTIVE");
        BigDecimal dailyTotal = BigDecimal.ZERO;
        for (Account ca : custAccts) {
            List<Transaction> txns = transactionRepository.findCashTransactionsForDate(
                    ca.getAcctId(), startOfDay, endOfDay);
            for (Transaction t : txns) {
                dailyTotal = dailyTotal.add(t.getTxnAmt().abs());
            }
        }

        if (dailyTotal.add(amt).compareTo(new BigDecimal("10000")) >= 0) {
            utilityService.generateAlert("CTR", "HIGH",
                    "CTR threshold: cust=" + custId + " daily_total=" + dailyTotal.add(amt),
                    "CUST", custId);
            utilityService.logAudit("BNK_TXN", null, "CTR",
                    "CTR triggered: cust=" + custId + " amt=" + amt + " daily=" + dailyTotal.add(amt));
        }

        if (amt.compareTo(new BigDecimal("8000")) >= 0 && amt.compareTo(new BigDecimal("9999")) <= 0) {
            BigDecimal acctDaily = dailyTotal(acctId, LocalDate.now());
            if (acctDaily.compareTo(new BigDecimal("9000")) > 0) {
                utilityService.generateAlert("STRUCTURING", "CRITICAL",
                        "Possible structuring: cust=" + custId + " amt=" + amt,
                        "CUST", custId);
            }
        }
    }

    public BigDecimal dailyTotal(Long acctId, LocalDate dt) {
        LocalDateTime startOfDay = dt.atStartOfDay();
        LocalDateTime endOfDay = dt.atTime(LocalTime.MAX);
        List<Transaction> txns = transactionRepository.findPostedByAcctIdAndDateRange(
                acctId, startOfDay, endOfDay);
        return txns.stream()
                .map(t -> t.getTxnAmt().abs())
                .reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    public void postBatch(Long batchId) {
        List<Transaction> pending = transactionRepository.findPendingByBatchId(batchId);
        int cnt = 0;
        for (Transaction txn : pending) {
            try {
                accountService.updateBalance(txn.getAcctId(), txn.getTxnAmt(), txn.getTxnTyp());
                txn.setStsCd("POSTED");
                txn.setPostDt(LocalDateTime.now());
                transactionRepository.save(txn);
                cnt++;
            } catch (Exception e) {
                txn.setStsCd("FAILED");
                txn.setDescr(txn.getDescr() + " [ERR: " + e.getMessage() + "]");
                transactionRepository.save(txn);
            }
        }
        utilityService.logAudit("BNK_TXN", null, "BATCH_POST",
                "Batch " + batchId + ": posted " + cnt + " transactions");
    }
}

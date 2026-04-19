package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.*;
import com.legacybank.repository.*;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

@Service
public class AccountService {

    private final AccountRepository accountRepository;
    private final AccountHoldRepository accountHoldRepository;
    private final TransactionRepository transactionRepository;
    private final FeeTransactionRepository feeTransactionRepository;
    private final ProductRepository productRepository;
    private final StopPaymentRepository stopPaymentRepository;
    private final CustomerService customerService;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    public AccountService(AccountRepository accountRepository,
                          AccountHoldRepository accountHoldRepository,
                          TransactionRepository transactionRepository,
                          FeeTransactionRepository feeTransactionRepository,
                          ProductRepository productRepository,
                          StopPaymentRepository stopPaymentRepository,
                          CustomerService customerService,
                          SequenceService sequenceService,
                          UtilityService utilityService) {
        this.accountRepository = accountRepository;
        this.accountHoldRepository = accountHoldRepository;
        this.transactionRepository = transactionRepository;
        this.feeTransactionRepository = feeTransactionRepository;
        this.productRepository = productRepository;
        this.stopPaymentRepository = stopPaymentRepository;
        this.customerService = customerService;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    public Long openAccount(Long custId, Long prodId, String typ, BigDecimal initDep, Long brId) {
        Customer cust = customerService.getCustomer(custId);
        if (!"ACTIVE".equals(cust.getStsCd())) {
            throw new BankException(20201, "Customer not active");
        }
        if (cust.getCipSts() == null || !List.of("VERIFIED", "PENDING").contains(cust.getCipSts())) {
            throw new BankException(20202, "CIP verification required");
        }
        if (!List.of("DDA", "SAV", "MMA", "CD").contains(typ)) {
            throw new BankException(20203, "Invalid account type: " + typ);
        }

        Product prod = productRepository.findByProdIdAndIsActive(prodId, "Y")
                .orElseThrow(() -> new BankException(20204, "Product not found or inactive"));

        if (initDep == null) initDep = BigDecimal.ZERO;
        if (initDep.compareTo(prod.getMinBal()) < 0) {
            throw new BankException(20205, "Initial deposit " + initDep + " below minimum " + prod.getMinBal());
        }

        long acctId = sequenceService.nextAcctId();
        String acctNo = utilityService.generateAccountNo(typ);

        Account acct = new Account();
        acct.setAcctId(acctId);
        acct.setAcctNo(acctNo);
        acct.setAcctTyp(typ);
        acct.setCustId(custId);
        acct.setProdId(prodId);
        acct.setBrId(brId != null ? brId : utilityService.getCurrentBranch());
        acct.setCurBal(initDep);
        acct.setAvlBal(initDep);
        acct.setHoldAmt(BigDecimal.ZERO);
        acct.setIntRt(prod.getIntRt());
        acct.setOdLimit("DDA".equals(typ) ? new BigDecimal("500") : BigDecimal.ZERO);
        acct.setStsCd("ACTIVE");
        acct.setOpenDt(LocalDateTime.now());
        acct.setCreDt(LocalDateTime.now());
        acct.setCreUsr(utilityService.getCurrentUser());

        accountRepository.save(acct);

        if (initDep.compareTo(BigDecimal.ZERO) > 0) {
            Transaction txn = new Transaction();
            txn.setTxnId(sequenceService.nextTxnId());
            txn.setAcctId(acctId);
            txn.setTxnTyp("DEP");
            txn.setTxnAmt(initDep);
            txn.setTxnDt(LocalDateTime.now());
            txn.setPostDt(LocalDateTime.now());
            txn.setEffDt(LocalDateTime.now());
            txn.setDescr("Opening deposit");
            txn.setStsCd("POSTED");
            txn.setBrId(brId != null ? brId : utilityService.getCurrentBranch());
            txn.setUsrId(utilityService.getCurrentUser());
            transactionRepository.save(txn);
        }

        utilityService.logAudit("BNK_ACCT", acctId, "OPEN",
                "Account opened: " + acctNo + " type=" + typ + " dep=" + initDep);
        return acctId;
    }

    public void closeAccount(Long acctId) {
        Account acct = getAccount(acctId);
        if ("CLOSED".equals(acct.getStsCd())) {
            throw new BankException(20210, "Account already closed");
        }
        long holdCnt = accountHoldRepository.countByAcctIdAndStsCd(acctId, "ACTIVE");
        if (holdCnt > 0) {
            throw new BankException(20211, "Cannot close account with active holds");
        }
        if (acct.getCurBal().compareTo(BigDecimal.ZERO) != 0) {
            Transaction txn = new Transaction();
            txn.setTxnId(sequenceService.nextTxnId());
            txn.setAcctId(acctId);
            txn.setTxnTyp("WD");
            txn.setTxnAmt(acct.getCurBal().negate());
            txn.setTxnDt(LocalDateTime.now());
            txn.setPostDt(LocalDateTime.now());
            txn.setEffDt(LocalDateTime.now());
            txn.setDescr("Closing balance withdrawal");
            txn.setStsCd("POSTED");
            txn.setUsrId(utilityService.getCurrentUser());
            transactionRepository.save(txn);
        }
        acct.setStsCd("CLOSED");
        acct.setCloseDt(LocalDateTime.now());
        acct.setCurBal(BigDecimal.ZERO);
        acct.setAvlBal(BigDecimal.ZERO);
        acct.setUpdDt(LocalDateTime.now());
        acct.setUpdUsr(utilityService.getCurrentUser());
        accountRepository.save(acct);
        utilityService.logAudit("BNK_ACCT", acctId, "CLOSE",
                "Account closed, final bal=" + acct.getCurBal());
    }

    public void freezeAccount(Long acctId, String reason) {
        Account acct = getAccount(acctId);
        if (!"ACTIVE".equals(acct.getStsCd())) {
            throw new BankException(20212, "Cannot freeze account");
        }
        acct.setStsCd("FROZEN");
        acct.setUpdDt(LocalDateTime.now());
        acct.setUpdUsr(utilityService.getCurrentUser());
        accountRepository.save(acct);
        utilityService.logAudit("BNK_ACCT", acctId, "FREEZE", "Frozen: " + reason);
        utilityService.generateAlert("ACCT_FREEZE", "HIGH",
                "Account " + acctId + " frozen: " + reason, "ACCT", acctId);
    }

    public void unfreezeAccount(Long acctId) {
        Account acct = getAccount(acctId);
        if (!"FROZEN".equals(acct.getStsCd())) {
            throw new BankException(20213, "Cannot unfreeze");
        }
        acct.setStsCd("ACTIVE");
        acct.setUpdDt(LocalDateTime.now());
        acct.setUpdUsr(utilityService.getCurrentUser());
        accountRepository.save(acct);
        utilityService.logAudit("BNK_ACCT", acctId, "UNFREEZE", "Account unfrozen");
    }

    public Account getAccount(Long acctId) {
        return accountRepository.findById(acctId)
                .orElseThrow(() -> new BankException(20214, "Account not found: " + acctId));
    }

    public Account getAccountByNo(String acctNo) {
        return accountRepository.findByAcctNo(acctNo)
                .orElseThrow(() -> new BankException(20215, "Account not found: " + acctNo));
    }

    public void updateBalance(Long acctId, BigDecimal amt, String typ) {
        Account acct = getAccount(acctId);
        BigDecimal newBal = acct.getCurBal().add(amt);
        if (amt.compareTo(BigDecimal.ZERO) < 0 &&
                newBal.compareTo(acct.getOdLimit().negate()) < 0) {
            throw new BankException(20216,
                    "Insufficient funds. Balance=" + acct.getCurBal() + " OD limit=" + acct.getOdLimit());
        }
        boolean wasPositive = acct.getCurBal().compareTo(BigDecimal.ZERO) >= 0;
        acct.setCurBal(newBal);
        acct.setAvlBal(newBal.subtract(acct.getHoldAmt()));
        acct.setLastTxnDt(LocalDateTime.now());
        acct.setUpdDt(LocalDateTime.now());
        accountRepository.save(acct);

        if (newBal.compareTo(BigDecimal.ZERO) < 0 && wasPositive) {
            FeeTransaction fee = new FeeTransaction();
            fee.setFeeId(sequenceService.nextFeeId());
            fee.setAcctId(acctId);
            fee.setFeeTyp("OD_FEE");
            fee.setFeeAmt(new BigDecimal("35"));
            fee.setFeeDt(LocalDateTime.now());
            feeTransactionRepository.save(fee);

            Transaction feeTxn = new Transaction();
            feeTxn.setTxnId(sequenceService.nextTxnId());
            feeTxn.setAcctId(acctId);
            feeTxn.setTxnTyp("OD_FEE");
            feeTxn.setTxnAmt(new BigDecimal("-35"));
            feeTxn.setTxnDt(LocalDateTime.now());
            feeTxn.setPostDt(LocalDateTime.now());
            feeTxn.setEffDt(LocalDateTime.now());
            feeTxn.setDescr("Overdraft fee");
            feeTxn.setStsCd("POSTED");
            transactionRepository.save(feeTxn);

            acct.setCurBal(acct.getCurBal().subtract(new BigDecimal("35")));
            acct.setAvlBal(acct.getAvlBal().subtract(new BigDecimal("35")));
            accountRepository.save(acct);

            utilityService.generateAlert("OD", "MEDIUM",
                    "Overdraft on acct " + acctId, "ACCT", acctId);
        }
    }

    public void addHold(Long acctId, BigDecimal amt, String typ, int days, String reason) {
        long holdId = sequenceService.nextHoldId();
        AccountHold hold = new AccountHold();
        hold.setHoldId(holdId);
        hold.setAcctId(acctId);
        hold.setHoldTyp(typ);
        hold.setHoldAmt(amt);
        hold.setEffDt(LocalDateTime.now());
        hold.setExpDt(LocalDateTime.now().plusDays(days));
        hold.setStsCd("ACTIVE");
        hold.setReason(reason);
        hold.setCreDt(LocalDateTime.now());
        hold.setCreUsr(utilityService.getCurrentUser());
        accountHoldRepository.save(hold);

        Account acct = getAccount(acctId);
        acct.setHoldAmt(acct.getHoldAmt().add(amt));
        acct.setAvlBal(acct.getAvlBal().subtract(amt));
        acct.setUpdDt(LocalDateTime.now());
        accountRepository.save(acct);

        utilityService.logAudit("BNK_ACCT_HOLD", holdId, "INSERT",
                "Hold placed: " + amt + " type=" + typ);
    }

    public void releaseHold(Long holdId) {
        AccountHold hold = accountHoldRepository.findById(holdId)
                .filter(h -> "ACTIVE".equals(h.getStsCd()))
                .orElseThrow(() -> new BankException(20217, "Hold not found or already released"));

        hold.setStsCd("RELEASED");
        accountHoldRepository.save(hold);

        Account acct = getAccount(hold.getAcctId());
        BigDecimal newHold = acct.getHoldAmt().subtract(hold.getHoldAmt()).max(BigDecimal.ZERO);
        acct.setHoldAmt(newHold);
        acct.setAvlBal(acct.getAvlBal().add(hold.getHoldAmt()));
        acct.setUpdDt(LocalDateTime.now());
        accountRepository.save(acct);
    }

    public void releaseExpiredHolds(Long acctId) {
        List<AccountHold> expired = accountHoldRepository
                .findByAcctIdAndStsCdAndExpDtBefore(acctId, "ACTIVE", LocalDateTime.now());
        for (AccountHold hold : expired) {
            releaseHold(hold.getHoldId());
        }
    }

    public void stopPayment(Long acctId, String chkFrom, String chkTo, String payee, BigDecimal amt) {
        long stopId = sequenceService.nextStopId();
        StopPayment sp = new StopPayment();
        sp.setStopId(stopId);
        sp.setAcctId(acctId);
        sp.setChkNoFrom(chkFrom);
        sp.setChkNoTo(chkTo != null ? chkTo : chkFrom);
        sp.setPayee(payee);
        sp.setAmt(amt);
        sp.setEffDt(LocalDateTime.now());
        sp.setExpDt(LocalDateTime.now().plusMonths(6));
        sp.setStsCd("ACTIVE");
        sp.setFeeAmt(new BigDecimal("30"));
        sp.setCreDt(LocalDateTime.now());
        sp.setCreUsr(utilityService.getCurrentUser());
        stopPaymentRepository.save(sp);

        FeeTransaction fee = new FeeTransaction();
        fee.setFeeId(sequenceService.nextFeeId());
        fee.setAcctId(acctId);
        fee.setFeeTyp("STOP_PMT");
        fee.setFeeAmt(new BigDecimal("30"));
        fee.setFeeDt(LocalDateTime.now());
        fee.setRefId(stopId);
        feeTransactionRepository.save(fee);

        Transaction feeTxn = new Transaction();
        feeTxn.setTxnId(sequenceService.nextTxnId());
        feeTxn.setAcctId(acctId);
        feeTxn.setTxnTyp("FEE");
        feeTxn.setTxnAmt(new BigDecimal("-30"));
        feeTxn.setTxnDt(LocalDateTime.now());
        feeTxn.setPostDt(LocalDateTime.now());
        feeTxn.setEffDt(LocalDateTime.now());
        feeTxn.setDescr("Stop payment fee");
        feeTxn.setStsCd("POSTED");
        transactionRepository.save(feeTxn);

        updateBalance(acctId, new BigDecimal("-30"), "FEE");
        utilityService.logAudit("BNK_STOP_PMT", stopId, "INSERT",
                "Stop payment: chk " + chkFrom + "-" + (chkTo != null ? chkTo : chkFrom));
    }

    public String checkStopPayment(Long acctId, String chkNo, String payee, BigDecimal amt) {
        List<StopPayment> stops = stopPaymentRepository
                .findByAcctIdAndStsCdAndExpDtAfter(acctId, "ACTIVE", LocalDateTime.now());
        for (StopPayment sp : stops) {
            if (chkNo.compareTo(sp.getChkNoFrom()) >= 0 &&
                    chkNo.compareTo(sp.getChkNoTo()) <= 0) {
                if (sp.getPayee() == null || sp.getPayee().equalsIgnoreCase(payee)) {
                    if (sp.getAmt() == null || sp.getAmt().compareTo(amt) == 0) {
                        return "Y";
                    }
                }
            }
        }
        return "N";
    }

    public void calcAvailableBalance(Long acctId) {
        Account acct = getAccount(acctId);
        List<AccountHold> holds = accountHoldRepository.findByAcctIdAndStsCd(acctId, "ACTIVE");
        BigDecimal totalHolds = holds.stream()
                .map(AccountHold::getHoldAmt)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        acct.setHoldAmt(totalHolds);
        acct.setAvlBal(acct.getCurBal().subtract(totalHolds));
        acct.setUpdDt(LocalDateTime.now());
        accountRepository.save(acct);
    }

    public void dormantCheck(Long acctId) {
        Account acct = getAccount(acctId);
        if (acct.getLastTxnDt() != null &&
                acct.getLastTxnDt().isBefore(LocalDateTime.now().minusDays(365)) &&
                "ACTIVE".equals(acct.getStsCd())) {
            acct.setStsCd("DORMANT");
            acct.setUpdDt(LocalDateTime.now());
            accountRepository.save(acct);
            utilityService.logAudit("BNK_ACCT", acctId, "DORMANT",
                    "Account marked dormant, last txn: " + acct.getLastTxnDt());
        }
    }

    public void batchDormant() {
        List<Account> accts = accountRepository
                .findPotentiallyDormantAccounts(LocalDateTime.now().minusDays(365));
        int cnt = 0;
        for (Account acct : accts) {
            dormantCheck(acct.getAcctId());
            cnt++;
        }
        utilityService.logAudit("BNK_ACCT", null, "BATCH",
                "Dormant check completed: " + cnt + " accounts");
    }

    public void batchEscheat() {
        List<Account> accts = accountRepository
                .findEscheatableAccounts(LocalDateTime.now().minusDays(365 * 3));
        int cnt = 0;
        for (Account acct : accts) {
            acct.setStsCd("ESCHEATED");
            acct.setCurBal(BigDecimal.ZERO);
            acct.setAvlBal(BigDecimal.ZERO);
            acct.setUpdDt(LocalDateTime.now());
            accountRepository.save(acct);

            Transaction txn = new Transaction();
            txn.setTxnId(sequenceService.nextTxnId());
            txn.setAcctId(acct.getAcctId());
            txn.setTxnTyp("ESCHEAT");
            txn.setTxnAmt(acct.getCurBal().negate());
            txn.setTxnDt(LocalDateTime.now());
            txn.setPostDt(LocalDateTime.now());
            txn.setEffDt(LocalDateTime.now());
            txn.setDescr("Escheatment to state");
            txn.setStsCd("POSTED");
            transactionRepository.save(txn);
            cnt++;
        }
        utilityService.logAudit("BNK_ACCT", null, "ESCHEAT", "Escheated " + cnt + " accounts");
    }

    public void changeProduct(Long acctId, Long newProdId) {
        Account acct = getAccount(acctId);
        Long oldProd = acct.getProdId();
        acct.setProdId(newProdId);
        acct.setUpdDt(LocalDateTime.now());
        acct.setUpdUsr(utilityService.getCurrentUser());
        accountRepository.save(acct);
        utilityService.logAudit("BNK_ACCT", acctId, "CHG_PROD", "Product changed",
                String.valueOf(oldProd), String.valueOf(newProdId));
    }
}

package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.GlAccount;
import com.legacybank.model.GlTransaction;
import com.legacybank.repository.GlAccountRepository;
import com.legacybank.repository.GlTransactionRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.*;
import java.util.stream.Collectors;

@Service
public class GlService {

    private final GlAccountRepository glAccountRepository;
    private final GlTransactionRepository glTransactionRepository;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    public GlService(GlAccountRepository glAccountRepository,
                     GlTransactionRepository glTransactionRepository,
                     SequenceService sequenceService,
                     UtilityService utilityService) {
        this.glAccountRepository = glAccountRepository;
        this.glTransactionRepository = glTransactionRepository;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    public void post(String glAcct, BigDecimal drAmt, BigDecimal crAmt,
                     String descr, String refTyp, Long refId) {
        GlAccount gl = glAccountRepository.findByGlAcctAndIsActive(glAcct, "Y")
                .orElseThrow(() -> new BankException(20501, "GL account not found: " + glAcct));

        long txnId = sequenceService.nextGlTxnId();
        GlTransaction txn = new GlTransaction();
        txn.setGlTxnId(txnId);
        txn.setGlId(gl.getGlId());
        txn.setTxnDt(LocalDateTime.now());
        txn.setDrAmt(drAmt != null ? drAmt : BigDecimal.ZERO);
        txn.setCrAmt(crAmt != null ? crAmt : BigDecimal.ZERO);
        txn.setDescr(descr);
        txn.setRefTyp(refTyp);
        txn.setRefId(refId);
        txn.setCreDt(LocalDateTime.now());
        txn.setCreUsr(utilityService.getCurrentUser());
        glTransactionRepository.save(txn);

        BigDecimal netAmt;
        if (List.of("ASSET", "EXPENSE").contains(gl.getGlTyp())) {
            netAmt = (drAmt != null ? drAmt : BigDecimal.ZERO)
                    .subtract(crAmt != null ? crAmt : BigDecimal.ZERO);
        } else {
            netAmt = (crAmt != null ? crAmt : BigDecimal.ZERO)
                    .subtract(drAmt != null ? drAmt : BigDecimal.ZERO);
        }
        gl.setCurBal(gl.getCurBal().add(netAmt));
        glAccountRepository.save(gl);
    }

    public void postPair(String drAcct, String crAcct, BigDecimal amt, String descr) {
        post(drAcct, amt, null, descr, null, null);
        post(crAcct, null, amt, descr, null, null);
    }

    public List<Map<String, Object>> trialBalance() {
        List<GlAccount> accounts = glAccountRepository.findByIsActiveOrderByGlAcct("Y");
        List<Map<String, Object>> result = new ArrayList<>();
        BigDecimal totalDr = BigDecimal.ZERO;
        BigDecimal totalCr = BigDecimal.ZERO;

        for (GlAccount gl : accounts) {
            BigDecimal dr = BigDecimal.ZERO;
            BigDecimal cr = BigDecimal.ZERO;
            if (List.of("ASSET", "EXPENSE").contains(gl.getGlTyp())) {
                if (gl.getCurBal().compareTo(BigDecimal.ZERO) >= 0) dr = gl.getCurBal();
                else cr = gl.getCurBal().abs();
            } else {
                if (gl.getCurBal().compareTo(BigDecimal.ZERO) >= 0) cr = gl.getCurBal();
                else dr = gl.getCurBal().abs();
            }
            totalDr = totalDr.add(dr);
            totalCr = totalCr.add(cr);
            result.add(Map.of(
                    "glAcct", gl.getGlAcct(),
                    "glNm", gl.getGlNm(),
                    "drBal", dr,
                    "crBal", cr
            ));
        }
        result.add(Map.of("glAcct", "TOTAL", "glNm", "Total", "drBal", totalDr, "crBal", totalCr));
        return result;
    }

    public Map<String, BigDecimal> incomeStatement(LocalDateTime fromDt, LocalDateTime toDt) {
        List<GlAccount> revenue = glAccountRepository.findByGlTypInAndIsActive(List.of("REVENUE"), "Y");
        List<GlAccount> expense = glAccountRepository.findByGlTypInAndIsActive(List.of("EXPENSE"), "Y");

        BigDecimal totalRevenue = revenue.stream().map(GlAccount::getCurBal).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal totalExpense = expense.stream().map(GlAccount::getCurBal).reduce(BigDecimal.ZERO, BigDecimal::add);

        Map<String, BigDecimal> result = new LinkedHashMap<>();
        result.put("totalRevenue", totalRevenue);
        result.put("totalExpense", totalExpense);
        result.put("netIncome", totalRevenue.subtract(totalExpense));
        return result;
    }

    public Map<String, BigDecimal> balanceSheet() {
        List<GlAccount> all = glAccountRepository.findByIsActiveOrderByGlAcct("Y");
        BigDecimal assets = all.stream().filter(g -> "ASSET".equals(g.getGlTyp()))
                .map(GlAccount::getCurBal).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal liabilities = all.stream().filter(g -> "LIABILITY".equals(g.getGlTyp()))
                .map(GlAccount::getCurBal).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal equity = all.stream().filter(g -> "EQUITY".equals(g.getGlTyp()))
                .map(GlAccount::getCurBal).reduce(BigDecimal.ZERO, BigDecimal::add);

        Map<String, BigDecimal> result = new LinkedHashMap<>();
        result.put("totalAssets", assets);
        result.put("totalLiabilities", liabilities);
        result.put("totalEquity", equity);
        result.put("liabilitiesPlusEquity", liabilities.add(equity));
        return result;
    }

    public void closePeriod(LocalDateTime periodEnd) {
        List<GlAccount> revenue = glAccountRepository.findByGlTypInAndIsActive(List.of("REVENUE"), "Y");
        List<GlAccount> expense = glAccountRepository.findByGlTypInAndIsActive(List.of("EXPENSE"), "Y");

        GlAccount retEarnings = glAccountRepository.findByGlAcct("3900")
                .orElseThrow(() -> new BankException(20502, "Retained earnings account not found"));

        BigDecimal totalRevenue = revenue.stream().map(GlAccount::getCurBal).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal totalExpense = expense.stream().map(GlAccount::getCurBal).reduce(BigDecimal.ZERO, BigDecimal::add);

        for (GlAccount gl : revenue) {
            if (gl.getCurBal().compareTo(BigDecimal.ZERO) != 0) {
                post(gl.getGlAcct(), gl.getCurBal(), null, "Period close", null, null);
            }
        }
        for (GlAccount gl : expense) {
            if (gl.getCurBal().compareTo(BigDecimal.ZERO) != 0) {
                post(gl.getGlAcct(), null, gl.getCurBal(), "Period close", null, null);
            }
        }

        BigDecimal netIncome = totalRevenue.subtract(totalExpense);
        retEarnings.setCurBal(retEarnings.getCurBal().add(netIncome));
        glAccountRepository.save(retEarnings);

        utilityService.logAudit("BNK_GL", null, "PRD_CLOSE",
                "Period closed: net income=" + netIncome);
    }
}

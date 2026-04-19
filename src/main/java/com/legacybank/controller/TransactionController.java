package com.legacybank.controller;

import com.legacybank.model.Transaction;
import com.legacybank.service.TransactionService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/transactions")
public class TransactionController {

    private final TransactionService transactionService;

    public TransactionController(TransactionService transactionService) {
        this.transactionService = transactionService;
    }

    @PostMapping("/deposit")
    public ResponseEntity<Map<String, Object>> deposit(@RequestBody Map<String, Object> req) {
        Long txnId = transactionService.deposit(
                Long.valueOf(req.get("acctId").toString()),
                new BigDecimal(req.get("amt").toString()),
                (String) req.get("descr"),
                (String) req.get("ref"));
        return ResponseEntity.ok(Map.of("txnId", txnId));
    }

    @PostMapping("/withdraw")
    public ResponseEntity<Map<String, Object>> withdraw(@RequestBody Map<String, Object> req) {
        Long txnId = transactionService.withdraw(
                Long.valueOf(req.get("acctId").toString()),
                new BigDecimal(req.get("amt").toString()),
                (String) req.get("descr"));
        return ResponseEntity.ok(Map.of("txnId", txnId));
    }

    @PostMapping("/transfer")
    public ResponseEntity<Map<String, Object>> transfer(@RequestBody Map<String, Object> req) {
        Long txnId = transactionService.transfer(
                Long.valueOf(req.get("fromAcct").toString()),
                Long.valueOf(req.get("toAcct").toString()),
                new BigDecimal(req.get("amt").toString()),
                (String) req.get("descr"));
        return ResponseEntity.ok(Map.of("txnId", txnId));
    }

    @PostMapping("/check-deposit")
    public ResponseEntity<Map<String, Object>> checkDeposit(@RequestBody Map<String, Object> req) {
        Long txnId = transactionService.checkDeposit(
                Long.valueOf(req.get("acctId").toString()),
                new BigDecimal(req.get("amt").toString()),
                (String) req.get("chkNo"),
                (String) req.get("drawnOn"));
        return ResponseEntity.ok(Map.of("txnId", txnId));
    }

    @PostMapping("/cash-deposit")
    public ResponseEntity<Map<String, Object>> cashDeposit(@RequestBody Map<String, Object> req) {
        Long txnId = transactionService.cashDeposit(
                Long.valueOf(req.get("acctId").toString()),
                new BigDecimal(req.get("amt").toString()));
        return ResponseEntity.ok(Map.of("txnId", txnId));
    }

    @PostMapping("/{txnId}/void")
    public ResponseEntity<Map<String, String>> voidTxn(@PathVariable Long txnId,
                                                        @RequestBody Map<String, String> req) {
        transactionService.voidTransaction(txnId, req.get("reason"));
        return ResponseEntity.ok(Map.of("status", "voided"));
    }

    @PostMapping("/{txnId}/reverse")
    public ResponseEntity<Map<String, String>> reverse(@PathVariable Long txnId,
                                                        @RequestBody Map<String, String> req) {
        transactionService.reverseTransaction(txnId, req.get("reason"));
        return ResponseEntity.ok(Map.of("status", "reversed"));
    }

    @GetMapping("/search")
    public ResponseEntity<List<Transaction>> search(
            @RequestParam Long acctId,
            @RequestParam(required = false) String typ,
            @RequestParam(required = false) String fromDt,
            @RequestParam(required = false) String toDt,
            @RequestParam(required = false) BigDecimal minAmt,
            @RequestParam(required = false) BigDecimal maxAmt) {
        return ResponseEntity.ok(transactionService.searchTransactions(acctId, typ,
                fromDt != null ? LocalDateTime.parse(fromDt) : null,
                toDt != null ? LocalDateTime.parse(toDt) : null,
                minAmt, maxAmt));
    }

    @PostMapping("/batch/{batchId}/post")
    public ResponseEntity<Map<String, String>> postBatch(@PathVariable Long batchId) {
        transactionService.postBatch(batchId);
        return ResponseEntity.ok(Map.of("status", "batch_posted"));
    }
}

package com.legacybank.controller;

import com.legacybank.model.Loan;
import com.legacybank.service.LoanService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/loans")
public class LoanController {

    private final LoanService loanService;

    public LoanController(LoanService loanService) {
        this.loanService = loanService;
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> originate(@RequestBody Map<String, Object> req) {
        Long loanId = loanService.originate(
                Long.valueOf(req.get("custId").toString()),
                (String) req.get("loanTyp"),
                new BigDecimal(req.get("amt").toString()),
                new BigDecimal(req.get("intRt").toString()),
                Integer.valueOf(req.get("termMths").toString()),
                (String) req.get("collDesc"),
                req.get("collVal") != null ? new BigDecimal(req.get("collVal").toString()) : null,
                req.get("brId") != null ? Long.valueOf(req.get("brId").toString()) : null
        );
        return ResponseEntity.ok(Map.of("loanId", loanId));
    }

    @GetMapping("/{loanId}")
    public ResponseEntity<Loan> get(@PathVariable Long loanId) {
        return ResponseEntity.ok(loanService.getLoan(loanId));
    }

    @PostMapping("/{loanId}/fund")
    public ResponseEntity<Map<String, String>> fund(@PathVariable Long loanId) {
        loanService.fund(loanId);
        return ResponseEntity.ok(Map.of("status", "funded"));
    }

    @PostMapping("/{loanId}/payment")
    public ResponseEntity<Map<String, String>> payment(@PathVariable Long loanId,
                                                        @RequestBody Map<String, Object> req) {
        loanService.applyPayment(loanId,
                new BigDecimal(req.get("amt").toString()),
                Boolean.TRUE.equals(req.get("extraPrin")));
        return ResponseEntity.ok(Map.of("status", "payment_applied"));
    }

    @GetMapping("/{loanId}/payoff")
    public ResponseEntity<Map<String, Object>> payoff(@PathVariable Long loanId) {
        BigDecimal amt = loanService.payoffAmount(loanId);
        return ResponseEntity.ok(Map.of("payoffAmount", amt));
    }

    @GetMapping("/{loanId}/amortization")
    public ResponseEntity<List<Map<String, Object>>> amortization(@PathVariable Long loanId) {
        return ResponseEntity.ok(loanService.generateAmortization(loanId));
    }

    @GetMapping("/calculate-payment")
    public ResponseEntity<Map<String, Object>> calcPayment(
            @RequestParam BigDecimal principal,
            @RequestParam BigDecimal rate,
            @RequestParam Integer term) {
        BigDecimal pmt = loanService.calcPayment(principal, rate, term);
        return ResponseEntity.ok(Map.of("monthlyPayment", pmt));
    }
}

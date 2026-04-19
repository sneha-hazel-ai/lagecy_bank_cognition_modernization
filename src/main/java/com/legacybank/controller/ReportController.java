package com.legacybank.controller;

import com.legacybank.service.ReportService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/reports")
public class ReportController {

    private final ReportService reportService;

    public ReportController(ReportService reportService) {
        this.reportService = reportService;
    }

    @GetMapping("/daily-summary")
    public ResponseEntity<Map<String, Object>> dailySummary(
            @RequestParam(required = false) String date) {
        LocalDate dt = date != null ? LocalDate.parse(date) : LocalDate.now();
        return ResponseEntity.ok(reportService.dailySummary(dt));
    }

    @GetMapping("/branch-summary")
    public ResponseEntity<List<Map<String, Object>>> branchSummary() {
        return ResponseEntity.ok(reportService.branchSummary());
    }

    @GetMapping("/deposit-summary")
    public ResponseEntity<Map<String, Object>> depositSummary() {
        return ResponseEntity.ok(reportService.depositSummary());
    }

    @GetMapping("/loan-portfolio")
    public ResponseEntity<List<Map<String, Object>>> loanPortfolio() {
        return ResponseEntity.ok(reportService.loanPortfolio());
    }

    @GetMapping("/delinquency")
    public ResponseEntity<List<Map<String, Object>>> delinquency() {
        return ResponseEntity.ok(reportService.delinquencyReport());
    }

    @GetMapping("/dormant-accounts")
    public ResponseEntity<List<Map<String, Object>>> dormantAccounts() {
        return ResponseEntity.ok(reportService.dormantAccountReport());
    }

    @GetMapping("/customer/{custId}/profile")
    public ResponseEntity<Map<String, Object>> customerProfile(@PathVariable Long custId) {
        return ResponseEntity.ok(reportService.customerProfile(custId));
    }

    @GetMapping("/alerts")
    public ResponseEntity<List<Map<String, Object>>> alerts() {
        return ResponseEntity.ok(reportService.alertReport());
    }

    @GetMapping("/eod-status")
    public ResponseEntity<List<Map<String, Object>>> eodStatus() {
        return ResponseEntity.ok(reportService.eodStatusReport());
    }
}

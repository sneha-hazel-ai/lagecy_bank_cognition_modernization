package com.legacybank.controller;

import com.legacybank.service.FeeService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.Map;

@RestController
@RequestMapping("/api/fees")
public class FeeController {

    private final FeeService feeService;

    public FeeController(FeeService feeService) {
        this.feeService = feeService;
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> assess(@RequestBody Map<String, Object> req) {
        Long feeId = feeService.assessFee(
                Long.valueOf(req.get("acctId").toString()),
                (String) req.get("feeTyp"),
                new BigDecimal(req.get("feeAmt").toString()),
                req.get("refId") != null ? Long.valueOf(req.get("refId").toString()) : null);
        return ResponseEntity.ok(Map.of("feeId", feeId));
    }

    @PostMapping("/{feeId}/waive")
    public ResponseEntity<Map<String, String>> waive(@PathVariable Long feeId,
                                                      @RequestBody Map<String, String> req) {
        feeService.waiveFee(feeId, req.get("reason"));
        return ResponseEntity.ok(Map.of("status", "waived"));
    }

    @PostMapping("/{feeId}/refund")
    public ResponseEntity<Map<String, String>> refund(@PathVariable Long feeId) {
        feeService.refundFee(feeId);
        return ResponseEntity.ok(Map.of("status", "refunded"));
    }

    @PostMapping("/batch/monthly")
    public ResponseEntity<Map<String, String>> batchMonthly() {
        feeService.batchMonthlyFees();
        return ResponseEntity.ok(Map.of("status", "monthly_fees_processed"));
    }

    @PostMapping("/batch/od-cleanup")
    public ResponseEntity<Map<String, String>> batchOdCleanup() {
        feeService.batchOdCleanup();
        return ResponseEntity.ok(Map.of("status", "od_cleanup_done"));
    }

    @PostMapping("/batch/nsf")
    public ResponseEntity<Map<String, String>> batchNsf() {
        feeService.batchNsfProcess();
        return ResponseEntity.ok(Map.of("status", "nsf_processed"));
    }
}

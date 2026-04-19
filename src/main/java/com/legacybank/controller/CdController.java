package com.legacybank.controller;

import com.legacybank.model.CertificateOfDeposit;
import com.legacybank.service.CdService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.Map;

@RestController
@RequestMapping("/api/cds")
public class CdController {

    private final CdService cdService;

    public CdController(CdService cdService) {
        this.cdService = cdService;
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> open(@RequestBody Map<String, Object> req) {
        Long cdId = cdService.openCd(
                Long.valueOf(req.get("acctId").toString()),
                new BigDecimal(req.get("principal").toString()),
                new BigDecimal(req.get("intRt").toString()),
                Integer.valueOf(req.get("termMths").toString()),
                (String) req.get("renewTyp"));
        return ResponseEntity.ok(Map.of("cdId", cdId));
    }

    @GetMapping("/{cdId}")
    public ResponseEntity<CertificateOfDeposit> get(@PathVariable Long cdId) {
        return ResponseEntity.ok(cdService.getCd(cdId));
    }

    @PostMapping("/{cdId}/early-withdraw")
    public ResponseEntity<Map<String, String>> earlyWithdraw(@PathVariable Long cdId) {
        cdService.earlyWithdraw(cdId);
        return ResponseEntity.ok(Map.of("status", "withdrawn"));
    }

    @PostMapping("/{cdId}/renew")
    public ResponseEntity<Map<String, String>> renew(@PathVariable Long cdId) {
        cdService.renew(cdId);
        return ResponseEntity.ok(Map.of("status", "renewed"));
    }

    @PostMapping("/batch/maturity")
    public ResponseEntity<Map<String, String>> batchMaturity() {
        cdService.batchMaturity();
        return ResponseEntity.ok(Map.of("status", "maturity_processed"));
    }
}

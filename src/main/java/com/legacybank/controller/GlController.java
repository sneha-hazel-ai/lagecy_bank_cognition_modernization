package com.legacybank.controller;

import com.legacybank.service.GlService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/gl")
public class GlController {

    private final GlService glService;

    public GlController(GlService glService) {
        this.glService = glService;
    }

    @PostMapping("/post")
    public ResponseEntity<Map<String, String>> post(@RequestBody Map<String, Object> req) {
        glService.post(
                (String) req.get("glAcct"),
                req.get("drAmt") != null ? new BigDecimal(req.get("drAmt").toString()) : null,
                req.get("crAmt") != null ? new BigDecimal(req.get("crAmt").toString()) : null,
                (String) req.get("descr"),
                (String) req.get("refTyp"),
                req.get("refId") != null ? Long.valueOf(req.get("refId").toString()) : null
        );
        return ResponseEntity.ok(Map.of("status", "posted"));
    }

    @PostMapping("/post-pair")
    public ResponseEntity<Map<String, String>> postPair(@RequestBody Map<String, Object> req) {
        glService.postPair(
                (String) req.get("drAcct"),
                (String) req.get("crAcct"),
                new BigDecimal(req.get("amt").toString()),
                (String) req.get("descr"));
        return ResponseEntity.ok(Map.of("status", "posted"));
    }

    @GetMapping("/trial-balance")
    public ResponseEntity<List<Map<String, Object>>> trialBalance() {
        return ResponseEntity.ok(glService.trialBalance());
    }

    @GetMapping("/income-statement")
    public ResponseEntity<Map<String, BigDecimal>> incomeStatement(
            @RequestParam(required = false) String fromDt,
            @RequestParam(required = false) String toDt) {
        return ResponseEntity.ok(glService.incomeStatement(
                fromDt != null ? LocalDateTime.parse(fromDt) : null,
                toDt != null ? LocalDateTime.parse(toDt) : null));
    }

    @GetMapping("/balance-sheet")
    public ResponseEntity<Map<String, BigDecimal>> balanceSheet() {
        return ResponseEntity.ok(glService.balanceSheet());
    }

    @PostMapping("/close-period")
    public ResponseEntity<Map<String, String>> closePeriod(@RequestBody Map<String, String> req) {
        glService.closePeriod(LocalDateTime.parse(req.get("periodEnd")));
        return ResponseEntity.ok(Map.of("status", "period_closed"));
    }
}

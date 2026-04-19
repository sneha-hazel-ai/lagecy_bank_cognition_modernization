package com.legacybank.controller;

import com.legacybank.model.Wire;
import com.legacybank.service.WireService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.Map;

@RestController
@RequestMapping("/api/wires")
public class WireController {

    private final WireService wireService;

    public WireController(WireService wireService) {
        this.wireService = wireService;
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> initiate(@RequestBody Map<String, Object> req) {
        Long wireId = wireService.initiate(
                Long.valueOf(req.get("acctId").toString()),
                (String) req.get("wireTyp"),
                new BigDecimal(req.get("amt").toString()),
                (String) req.get("benNm"),
                (String) req.get("benAcct"),
                (String) req.get("benAba"),
                (String) req.get("benBank"),
                (String) req.get("memo"));
        return ResponseEntity.ok(Map.of("wireId", wireId));
    }

    @GetMapping("/{wireId}")
    public ResponseEntity<Wire> get(@PathVariable Long wireId) {
        return ResponseEntity.ok(wireService.getWire(wireId));
    }

    @PostMapping("/{wireId}/approve")
    public ResponseEntity<Map<String, String>> approve(@PathVariable Long wireId) {
        wireService.approve(wireId);
        return ResponseEntity.ok(Map.of("status", "approved"));
    }

    @PostMapping("/{wireId}/reject")
    public ResponseEntity<Map<String, String>> reject(@PathVariable Long wireId,
                                                       @RequestBody Map<String, String> req) {
        wireService.reject(wireId, req.get("reason"));
        return ResponseEntity.ok(Map.of("status", "rejected"));
    }

    @PostMapping("/{wireId}/process")
    public ResponseEntity<Map<String, String>> process(@PathVariable Long wireId) {
        wireService.process(wireId);
        return ResponseEntity.ok(Map.of("status", "processed"));
    }

    @PostMapping("/receive")
    public ResponseEntity<Map<String, String>> receive(@RequestBody Map<String, Object> req) {
        wireService.receive(
                Long.valueOf(req.get("acctId").toString()),
                new BigDecimal(req.get("amt").toString()),
                (String) req.get("origNm"),
                (String) req.get("origAcct"),
                (String) req.get("origAba"),
                (String) req.get("memo"));
        return ResponseEntity.ok(Map.of("status", "received"));
    }
}

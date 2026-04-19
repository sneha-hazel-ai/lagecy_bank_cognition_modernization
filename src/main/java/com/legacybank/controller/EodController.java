package com.legacybank.controller;

import com.legacybank.service.EodService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.Map;

@RestController
@RequestMapping("/api/eod")
public class EodController {

    private final EodService eodService;

    public EodController(EodService eodService) {
        this.eodService = eodService;
    }

    @PostMapping("/run")
    public ResponseEntity<Map<String, Object>> run(@RequestBody(required = false) Map<String, String> req) {
        LocalDate busDt = req != null && req.get("busDt") != null
                ? LocalDate.parse(req.get("busDt"))
                : LocalDate.now();
        Long logId = eodService.runEod(busDt);
        return ResponseEntity.ok(Map.of("logId", logId, "status", "completed"));
    }
}

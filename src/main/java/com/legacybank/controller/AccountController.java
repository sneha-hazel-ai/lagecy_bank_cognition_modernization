package com.legacybank.controller;

import com.legacybank.model.Account;
import com.legacybank.service.AccountService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.Map;

@RestController
@RequestMapping("/api/accounts")
public class AccountController {

    private final AccountService accountService;

    public AccountController(AccountService accountService) {
        this.accountService = accountService;
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> open(@RequestBody Map<String, Object> req) {
        Long acctId = accountService.openAccount(
                Long.valueOf(req.get("custId").toString()),
                Long.valueOf(req.get("prodId").toString()),
                (String) req.get("acctTyp"),
                req.get("initDep") != null ? new BigDecimal(req.get("initDep").toString()) : null,
                req.get("brId") != null ? Long.valueOf(req.get("brId").toString()) : null
        );
        return ResponseEntity.ok(Map.of("acctId", acctId));
    }

    @GetMapping("/{acctId}")
    public ResponseEntity<Account> get(@PathVariable Long acctId) {
        return ResponseEntity.ok(accountService.getAccount(acctId));
    }

    @GetMapping("/number/{acctNo}")
    public ResponseEntity<Account> getByNo(@PathVariable String acctNo) {
        return ResponseEntity.ok(accountService.getAccountByNo(acctNo));
    }

    @PostMapping("/{acctId}/close")
    public ResponseEntity<Map<String, String>> close(@PathVariable Long acctId) {
        accountService.closeAccount(acctId);
        return ResponseEntity.ok(Map.of("status", "closed"));
    }

    @PostMapping("/{acctId}/freeze")
    public ResponseEntity<Map<String, String>> freeze(@PathVariable Long acctId,
                                                       @RequestBody Map<String, String> req) {
        accountService.freezeAccount(acctId, req.get("reason"));
        return ResponseEntity.ok(Map.of("status", "frozen"));
    }

    @PostMapping("/{acctId}/unfreeze")
    public ResponseEntity<Map<String, String>> unfreeze(@PathVariable Long acctId) {
        accountService.unfreezeAccount(acctId);
        return ResponseEntity.ok(Map.of("status", "unfrozen"));
    }

    @PostMapping("/{acctId}/hold")
    public ResponseEntity<Map<String, String>> addHold(@PathVariable Long acctId,
                                                        @RequestBody Map<String, Object> req) {
        accountService.addHold(acctId,
                new BigDecimal(req.get("amt").toString()),
                (String) req.get("holdTyp"),
                Integer.parseInt(req.get("days").toString()),
                (String) req.get("reason"));
        return ResponseEntity.ok(Map.of("status", "hold_placed"));
    }

    @PostMapping("/hold/{holdId}/release")
    public ResponseEntity<Map<String, String>> releaseHold(@PathVariable Long holdId) {
        accountService.releaseHold(holdId);
        return ResponseEntity.ok(Map.of("status", "released"));
    }

    @PostMapping("/{acctId}/stop-payment")
    public ResponseEntity<Map<String, String>> stopPayment(@PathVariable Long acctId,
                                                            @RequestBody Map<String, Object> req) {
        accountService.stopPayment(acctId,
                (String) req.get("chkFrom"),
                (String) req.get("chkTo"),
                (String) req.get("payee"),
                req.get("amt") != null ? new BigDecimal(req.get("amt").toString()) : null);
        return ResponseEntity.ok(Map.of("status", "stop_payment_placed"));
    }

    @PostMapping("/{acctId}/product")
    public ResponseEntity<Map<String, String>> changeProduct(@PathVariable Long acctId,
                                                              @RequestBody Map<String, Object> req) {
        accountService.changeProduct(acctId, Long.valueOf(req.get("prodId").toString()));
        return ResponseEntity.ok(Map.of("status", "product_changed"));
    }
}

package com.legacybank.controller;

import com.legacybank.model.Customer;
import com.legacybank.service.CustomerService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/customers")
public class CustomerController {

    private final CustomerService customerService;

    public CustomerController(CustomerService customerService) {
        this.customerService = customerService;
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> create(@RequestBody Map<String, Object> req) {
        Long custId = customerService.createCustomer(
                (String) req.get("custTyp"),
                (String) req.get("frstNm"),
                (String) req.get("lastNm"),
                (String) req.get("midNm"),
                (String) req.get("busNm"),
                (String) req.get("ssnTin"),
                req.get("dob") != null ? LocalDate.parse((String) req.get("dob")) : null,
                (String) req.get("addr1"),
                (String) req.get("addr2"),
                (String) req.get("city"),
                (String) req.get("stCd"),
                (String) req.get("zip"),
                (String) req.get("phHm"),
                (String) req.get("phWk"),
                (String) req.get("phMb"),
                (String) req.get("email"),
                (String) req.get("dlNo"),
                (String) req.get("dlSt"),
                req.get("brId") != null ? Long.valueOf(req.get("brId").toString()) : null
        );
        return ResponseEntity.ok(Map.of("custId", custId));
    }

    @GetMapping("/{custId}")
    public ResponseEntity<Customer> get(@PathVariable Long custId) {
        return ResponseEntity.ok(customerService.getCustomer(custId));
    }

    @GetMapping("/ssn/{ssn}")
    public ResponseEntity<Customer> getBySsn(@PathVariable String ssn) {
        return ResponseEntity.ok(customerService.getCustomerBySsn(ssn));
    }

    @PutMapping("/{custId}")
    public ResponseEntity<Map<String, String>> update(@PathVariable Long custId,
                                                       @RequestBody Map<String, String> req) {
        customerService.updateCustomer(custId, req.get("field"), req.get("value"));
        return ResponseEntity.ok(Map.of("status", "updated"));
    }

    @PostMapping("/{custId}/close")
    public ResponseEntity<Map<String, String>> close(@PathVariable Long custId) {
        customerService.closeCustomer(custId);
        return ResponseEntity.ok(Map.of("status", "closed"));
    }

    @GetMapping("/search")
    public ResponseEntity<List<Customer>> search(
            @RequestParam(required = false) String lastNm,
            @RequestParam(required = false) String frstNm,
            @RequestParam(required = false) String ssn,
            @RequestParam(required = false) String ph) {
        return ResponseEntity.ok(customerService.searchCustomers(lastNm, frstNm, ssn, ph));
    }

    @PostMapping("/{custId}/merge/{toId}")
    public ResponseEntity<Map<String, String>> merge(@PathVariable Long custId, @PathVariable Long toId) {
        customerService.mergeCustomers(custId, toId);
        return ResponseEntity.ok(Map.of("status", "merged"));
    }

    @PostMapping("/{custId}/kyc")
    public ResponseEntity<Map<String, String>> kyc(@PathVariable Long custId,
                                                    @RequestBody Map<String, String> req) {
        customerService.updateKyc(custId, req.get("status"));
        return ResponseEntity.ok(Map.of("status", "updated"));
    }

    @PostMapping("/{custId}/cip")
    public ResponseEntity<Map<String, String>> cip(@PathVariable Long custId) {
        customerService.cipVerify(custId);
        return ResponseEntity.ok(Map.of("status", "verified"));
    }

    @GetMapping("/{custId}/risk")
    public ResponseEntity<Map<String, Object>> risk(@PathVariable Long custId) {
        int score = customerService.riskScore(custId);
        return ResponseEntity.ok(Map.of("custId", custId, "riskScore", score));
    }

    @GetMapping("/{custId}/totals")
    public ResponseEntity<Map<String, Object>> totals(@PathVariable Long custId) {
        BigDecimal dep = customerService.totalDeposits(custId);
        BigDecimal loans = customerService.totalLoans(custId);
        return ResponseEntity.ok(Map.of("deposits", dep, "loans", loans, "total", dep.add(loans)));
    }
}

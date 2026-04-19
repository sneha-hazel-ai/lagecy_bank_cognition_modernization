package com.legacybank.controller;

import com.legacybank.service.SecurityService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/security")
public class SecurityController {

    private final SecurityService securityService;

    public SecurityController(SecurityService securityService) {
        this.securityService = securityService;
    }

    @PostMapping("/login")
    public ResponseEntity<Map<String, String>> login(@RequestBody Map<String, String> req) {
        String result = securityService.login(req.get("usrId"), req.get("password"));
        return ResponseEntity.ok(Map.of("status", result));
    }

    @PostMapping("/change-password")
    public ResponseEntity<Map<String, String>> changePassword(@RequestBody Map<String, String> req) {
        securityService.changePassword(req.get("usrId"), req.get("oldPwd"), req.get("newPwd"));
        return ResponseEntity.ok(Map.of("status", "password_changed"));
    }

    @PostMapping("/reset-password")
    public ResponseEntity<Map<String, String>> resetPassword(@RequestBody Map<String, String> req) {
        securityService.resetPassword(req.get("usrId"), req.get("newPwd"));
        return ResponseEntity.ok(Map.of("status", "password_reset"));
    }

    @PostMapping("/users")
    public ResponseEntity<Map<String, String>> createUser(@RequestBody Map<String, Object> req) {
        securityService.createUser(
                (String) req.get("usrId"),
                (String) req.get("usrNm"),
                (String) req.get("password"),
                (String) req.get("roleCd"),
                req.get("brId") != null ? Long.valueOf(req.get("brId").toString()) : null);
        return ResponseEntity.ok(Map.of("status", "user_created"));
    }

    @PostMapping("/users/{usrId}/disable")
    public ResponseEntity<Map<String, String>> disableUser(@PathVariable String usrId) {
        securityService.disableUser(usrId);
        return ResponseEntity.ok(Map.of("status", "user_disabled"));
    }

    @GetMapping("/users/{usrId}/has-role/{roleCd}")
    public ResponseEntity<Map<String, Boolean>> hasRole(@PathVariable String usrId,
                                                         @PathVariable String roleCd) {
        return ResponseEntity.ok(Map.of("hasRole", securityService.hasRole(usrId, roleCd)));
    }

    @GetMapping("/users/{usrId}/check-permission/{action}")
    public ResponseEntity<Map<String, Boolean>> checkPermission(@PathVariable String usrId,
                                                                 @PathVariable String action) {
        return ResponseEntity.ok(Map.of("hasPermission", securityService.checkPermission(usrId, action)));
    }
}

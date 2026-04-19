package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.BankUser;
import com.legacybank.repository.UserRepository;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDateTime;
import java.util.HexFormat;
import java.util.regex.Pattern;

@Service
public class SecurityService {

    private final UserRepository userRepository;
    private final UtilityService utilityService;

    private static final Pattern UPPER = Pattern.compile("[A-Z]");
    private static final Pattern LOWER = Pattern.compile("[a-z]");
    private static final Pattern DIGIT = Pattern.compile("[0-9]");
    private static final Pattern SPECIAL = Pattern.compile("[^A-Za-z0-9]");

    public SecurityService(UserRepository userRepository, UtilityService utilityService) {
        this.userRepository = userRepository;
        this.utilityService = utilityService;
    }

    public String login(String usrId, String password) {
        BankUser user = userRepository.findById(usrId.toUpperCase())
                .orElseThrow(() -> new BankException(20801, "Invalid credentials"));

        if (!"Y".equals(user.getIsActive())) {
            throw new BankException(20802, "Account disabled");
        }
        if (user.getLockDt() != null && user.getLockDt().isAfter(LocalDateTime.now().minusMinutes(30))) {
            throw new BankException(20803, "Account locked. Try again later");
        }
        if (user.getPwdExpDt() != null && user.getPwdExpDt().isBefore(LocalDateTime.now())) {
            throw new BankException(20804, "Password expired");
        }

        String hash = hashPassword(password, usrId.toUpperCase());
        if (!hash.equals(user.getPwdHash())) {
            user.setFailCnt(user.getFailCnt() + 1);
            if (user.getFailCnt() >= 5) {
                user.setLockDt(LocalDateTime.now());
                user.setFailCnt(0);
                utilityService.generateAlert("LOCKOUT", "HIGH",
                        "User locked out: " + usrId, "USER", null);
            }
            userRepository.save(user);
            utilityService.logAudit("BNK_USR", null, "LOGIN_FAIL", "Failed login: " + usrId);
            throw new BankException(20805, "Invalid credentials");
        }

        user.setFailCnt(0);
        user.setLockDt(null);
        user.setLastLogin(LocalDateTime.now());
        user.setUpdDt(LocalDateTime.now());
        userRepository.save(user);

        utilityService.setCurrentUser(usrId.toUpperCase());
        utilityService.setCurrentBranch(user.getBrId());
        utilityService.logAudit("BNK_USR", null, "LOGIN", "Successful login: " + usrId);
        return "Login successful";
    }

    public void changePassword(String usrId, String oldPwd, String newPwd) {
        BankUser user = userRepository.findById(usrId.toUpperCase())
                .orElseThrow(() -> new BankException(20806, "User not found"));

        String oldHash = hashPassword(oldPwd, usrId.toUpperCase());
        if (!oldHash.equals(user.getPwdHash())) {
            throw new BankException(20807, "Current password incorrect");
        }

        validatePasswordPolicy(newPwd);

        user.setPwdHash(hashPassword(newPwd, usrId.toUpperCase()));
        user.setPwdExpDt(LocalDateTime.now().plusDays(90));
        user.setUpdDt(LocalDateTime.now());
        userRepository.save(user);
        utilityService.logAudit("BNK_USR", null, "PWD_CHG", "Password changed: " + usrId);
    }

    public void resetPassword(String usrId, String newPwd) {
        BankUser user = userRepository.findById(usrId.toUpperCase())
                .orElseThrow(() -> new BankException(20808, "User not found"));

        validatePasswordPolicy(newPwd);

        user.setPwdHash(hashPassword(newPwd, usrId.toUpperCase()));
        user.setPwdExpDt(LocalDateTime.now());
        user.setFailCnt(0);
        user.setLockDt(null);
        user.setUpdDt(LocalDateTime.now());
        userRepository.save(user);
        utilityService.logAudit("BNK_USR", null, "PWD_RESET", "Password reset: " + usrId);
    }

    public void createUser(String usrId, String usrNm, String pwd, String roleCd, Long brId) {
        if (userRepository.existsById(usrId.toUpperCase())) {
            throw new BankException(20809, "User already exists");
        }
        validatePasswordPolicy(pwd);

        BankUser user = new BankUser();
        user.setUsrId(usrId.toUpperCase());
        user.setUsrNm(usrNm);
        user.setPwdHash(hashPassword(pwd, usrId.toUpperCase()));
        user.setRoleCd(roleCd);
        user.setBrId(brId);
        user.setIsActive("Y");
        user.setPwdExpDt(LocalDateTime.now().plusDays(90));
        user.setCreDt(LocalDateTime.now());
        userRepository.save(user);
        utilityService.logAudit("BNK_USR", null, "CREATE", "User created: " + usrId);
    }

    public void disableUser(String usrId) {
        BankUser user = userRepository.findById(usrId.toUpperCase())
                .orElseThrow(() -> new BankException(20810, "User not found"));
        user.setIsActive("N");
        user.setUpdDt(LocalDateTime.now());
        userRepository.save(user);
        utilityService.logAudit("BNK_USR", null, "DISABLE", "User disabled: " + usrId);
    }

    public boolean hasRole(String usrId, String roleCd) {
        return userRepository.findById(usrId.toUpperCase())
                .filter(u -> "Y".equals(u.getIsActive()))
                .map(u -> roleCd.equals(u.getRoleCd()) || "ADMIN".equals(u.getRoleCd()))
                .orElse(false);
    }

    public boolean checkPermission(String usrId, String action) {
        BankUser user = userRepository.findById(usrId.toUpperCase()).orElse(null);
        if (user == null || !"Y".equals(user.getIsActive())) return false;
        if ("ADMIN".equals(user.getRoleCd())) return true;
        return switch (action) {
            case "WIRE_APPROVE" -> java.util.List.of("MANAGER", "OFFICER").contains(user.getRoleCd());
            case "ACCT_CLOSE" -> java.util.List.of("MANAGER", "OFFICER").contains(user.getRoleCd());
            case "LOAN_APPROVE" -> "OFFICER".equals(user.getRoleCd());
            case "FEE_WAIVE" -> java.util.List.of("MANAGER", "OFFICER").contains(user.getRoleCd());
            default -> true;
        };
    }

    private void validatePasswordPolicy(String pwd) {
        if (pwd == null || pwd.length() < 8) {
            throw new BankException(20811, "Password must be at least 8 characters");
        }
        if (!UPPER.matcher(pwd).find()) {
            throw new BankException(20812, "Password must contain uppercase letter");
        }
        if (!LOWER.matcher(pwd).find()) {
            throw new BankException(20813, "Password must contain lowercase letter");
        }
        if (!DIGIT.matcher(pwd).find()) {
            throw new BankException(20814, "Password must contain digit");
        }
        if (!SPECIAL.matcher(pwd).find()) {
            throw new BankException(20815, "Password must contain special character");
        }
    }

    private String hashPassword(String password, String salt) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            md.update(salt.getBytes(StandardCharsets.UTF_8));
            byte[] hash = md.digest(password.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(hash);
        } catch (NoSuchAlgorithmException e) {
            throw new BankException(20899, "Hashing error");
        }
    }

}

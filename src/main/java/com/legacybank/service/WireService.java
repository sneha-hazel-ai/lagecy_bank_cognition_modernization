package com.legacybank.service;

import com.legacybank.exception.BankException;
import com.legacybank.model.Account;
import com.legacybank.model.Wire;
import com.legacybank.repository.WireRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

@Service
public class WireService {

    private final WireRepository wireRepository;
    private final AccountService accountService;
    private final GlService glService;
    private final SequenceService sequenceService;
    private final UtilityService utilityService;

    public WireService(WireRepository wireRepository,
                       AccountService accountService,
                       GlService glService,
                       SequenceService sequenceService,
                       UtilityService utilityService) {
        this.wireRepository = wireRepository;
        this.accountService = accountService;
        this.glService = glService;
        this.sequenceService = sequenceService;
        this.utilityService = utilityService;
    }

    public Long initiate(Long acctId, String wireTyp, BigDecimal amt,
                         String benNm, String benAcct, String benAba, String benBank,
                         String memo) {
        Account acct = accountService.getAccount(acctId);
        if (!"ACTIVE".equals(acct.getStsCd())) {
            throw new BankException(20601, "Account not active");
        }
        if (amt.compareTo(BigDecimal.ZERO) <= 0) {
            throw new BankException(20602, "Wire amount must be positive");
        }
        if ("DOM".equals(wireTyp) && !utilityService.isValidAba(benAba)) {
            throw new BankException(20603, "Invalid ABA routing number");
        }
        if (amt.compareTo(acct.getAvlBal()) > 0) {
            throw new BankException(20604, "Insufficient available balance");
        }

        long wireId = sequenceService.nextWireId();
        Wire wire = new Wire();
        wire.setWireId(wireId);
        wire.setAcctId(acctId);
        wire.setWireTyp(wireTyp);
        wire.setWireDir("OUT");
        wire.setAmt(amt);
        wire.setBenNm(benNm != null ? benNm.toUpperCase() : null);
        wire.setBenAcct(benAcct);
        wire.setBenAba(benAba);
        wire.setBenBank(benBank);
        wire.setOrigNm("ACCOUNT HOLDER");
        wire.setOrigAcct(acct.getAcctNo());
        wire.setMemo(memo);
        wire.setStsCd("PENDING");
        wire.setCreDt(LocalDateTime.now());
        wire.setCreUsr(utilityService.getCurrentUser());
        wireRepository.save(wire);

        accountService.addHold(acctId, amt, "WIRE", 1, "Wire hold #" + wireId);

        ofacScreen(wireId);

        utilityService.logAudit("BNK_WIRE", wireId, "INITIATE",
                "Wire initiated: " + amt + " to " + benNm);
        return wireId;
    }

    public void approve(Long wireId) {
        Wire wire = getWire(wireId);
        if (!"PENDING".equals(wire.getStsCd())) {
            throw new BankException(20605, "Wire not in PENDING status");
        }
        String usr = utilityService.getCurrentUser();
        if (usr != null && usr.equals(wire.getCreUsr())) {
            throw new BankException(20606, "Cannot approve own wire");
        }
        wire.setStsCd("APPROVED");
        wire.setApprUsr(usr);
        wire.setApprDt(LocalDateTime.now());
        wireRepository.save(wire);
        utilityService.logAudit("BNK_WIRE", wireId, "APPROVE", "Wire approved by " + usr);
    }

    public void reject(Long wireId, String reason) {
        Wire wire = getWire(wireId);
        if (!"PENDING".equals(wire.getStsCd())) {
            throw new BankException(20607, "Wire not in PENDING status");
        }
        wire.setStsCd("REJECTED");
        wireRepository.save(wire);
        utilityService.logAudit("BNK_WIRE", wireId, "REJECT", "Wire rejected: " + reason);
    }

    public void process(Long wireId) {
        Wire wire = getWire(wireId);
        if (!"APPROVED".equals(wire.getStsCd())) {
            throw new BankException(20608, "Wire not approved");
        }
        accountService.updateBalance(wire.getAcctId(), wire.getAmt().negate(), "WIRE");
        wire.setStsCd("SENT");
        wireRepository.save(wire);

        try {
            glService.postPair("1200", "1010", wire.getAmt(), "Wire out #" + wireId);
        } catch (Exception ignored) {
            // GL posting is best-effort
        }

        if (wire.getAmt().compareTo(new BigDecimal("10000")) >= 0) {
            utilityService.generateAlert("WIRE_LG", "HIGH",
                    "Large wire: " + wire.getAmt() + " to " + wire.getBenNm(), "WIRE", wireId);
        }
        utilityService.logAudit("BNK_WIRE", wireId, "PROCESS", "Wire sent: " + wire.getAmt());
    }

    public void receive(Long acctId, BigDecimal amt, String origNm, String origAcct,
                        String origAba, String memo) {
        long wireId = sequenceService.nextWireId();
        Wire wire = new Wire();
        wire.setWireId(wireId);
        wire.setAcctId(acctId);
        wire.setWireTyp("DOM");
        wire.setWireDir("IN");
        wire.setAmt(amt);
        wire.setOrigNm(origNm != null ? origNm.toUpperCase() : null);
        wire.setOrigAcct(origAcct);
        wire.setOrigAba(origAba);
        wire.setMemo(memo);
        wire.setStsCd("RECEIVED");
        wire.setCreDt(LocalDateTime.now());
        wire.setCreUsr(utilityService.getCurrentUser());
        wireRepository.save(wire);

        accountService.updateBalance(acctId, amt, "WIRE_IN");
        ofacScreen(wireId);
        utilityService.logAudit("BNK_WIRE", wireId, "RECEIVE",
                "Wire received: " + amt + " from " + origNm);
    }

    public void ofacScreen(Long wireId) {
        Wire wire = getWire(wireId);
        String name = "OUT".equals(wire.getWireDir()) ? wire.getBenNm() : wire.getOrigNm();
        if (name == null) return;
        String upperName = name.toUpperCase();
        List<String> ofacNames = List.of("SANCTIONED ENTITY", "BLOCKED PERSON", "SDN TEST");
        for (String ofac : ofacNames) {
            if (upperName.contains(ofac)) {
                wire.setStsCd("OFAC_HOLD");
                wireRepository.save(wire);
                utilityService.generateAlert("OFAC", "CRITICAL",
                        "OFAC match: " + name + " wire=" + wireId, "WIRE", wireId);
                utilityService.logAudit("BNK_WIRE", wireId, "OFAC",
                        "OFAC match: " + name);
                return;
            }
        }
    }

    public Wire getWire(Long wireId) {
        return wireRepository.findById(wireId)
                .orElseThrow(() -> new BankException(20610, "Wire not found: " + wireId));
    }
}

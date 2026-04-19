package com.legacybank.repository;

import com.legacybank.model.GlAccount;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;
import java.util.Optional;

public interface GlAccountRepository extends MongoRepository<GlAccount, Long> {
    Optional<GlAccount> findByGlAcctAndIsActive(String glAcct, String isActive);
    Optional<GlAccount> findByGlAcct(String glAcct);
    List<GlAccount> findByIsActiveOrderByGlAcct(String isActive);
    List<GlAccount> findByGlTypInAndIsActive(List<String> types, String isActive);
}

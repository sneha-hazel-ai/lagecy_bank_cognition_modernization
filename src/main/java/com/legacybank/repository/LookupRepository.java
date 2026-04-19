package com.legacybank.repository;

import com.legacybank.model.Lookup;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;
import java.util.Optional;

public interface LookupRepository extends MongoRepository<Lookup, String> {
    Optional<Lookup> findByLkpTypAndLkpCdAndIsActive(String lkpTyp, String lkpCd, String isActive);
    List<Lookup> findByLkpTypAndIsActive(String lkpTyp, String isActive);
    long countByLkpTypAndLkpCdAndIsActive(String lkpTyp, String lkpCd, String isActive);
}

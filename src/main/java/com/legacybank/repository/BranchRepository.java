package com.legacybank.repository;

import com.legacybank.model.Branch;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;
import java.util.Optional;

public interface BranchRepository extends MongoRepository<Branch, Long> {
    Optional<Branch> findByBrCd(String brCd);
    List<Branch> findByStsCd(String stsCd);
}

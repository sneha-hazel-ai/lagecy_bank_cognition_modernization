package com.legacybank.repository;

import com.legacybank.model.CertificateOfDeposit;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.data.mongodb.repository.Query;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

public interface CertificateOfDepositRepository extends MongoRepository<CertificateOfDeposit, Long> {
    Optional<CertificateOfDeposit> findByAcctId(Long acctId);

    @Query("{ 'stsCd': 'ACTIVE', 'matDt': { $lte: ?0 } }")
    List<CertificateOfDeposit> findMatureCds(LocalDateTime date);

    @Query("{ 'stsCd': 'ACTIVE', 'matDt': { $lte: ?0 } }")
    List<CertificateOfDeposit> findMaturingWithinDays(LocalDateTime date);

    List<CertificateOfDeposit> findByStsCd(String stsCd);
}

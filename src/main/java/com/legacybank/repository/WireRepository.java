package com.legacybank.repository;

import com.legacybank.model.Wire;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.time.LocalDateTime;
import java.util.List;

public interface WireRepository extends MongoRepository<Wire, Long> {
    List<Wire> findByAcctIdOrderByCreDtDesc(Long acctId);
    List<Wire> findByStsCd(String stsCd);
    List<Wire> findByStsCdOrderByCreDt(String stsCd);
    List<Wire> findByAcctIdAndStsCdAndCreDtBetweenOrderByCreDtDesc(
            Long acctId, String stsCd, LocalDateTime from, LocalDateTime to);
    long countByStsCd(String stsCd);
}

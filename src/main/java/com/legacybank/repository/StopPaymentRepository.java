package com.legacybank.repository;

import com.legacybank.model.StopPayment;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.time.LocalDateTime;
import java.util.List;

public interface StopPaymentRepository extends MongoRepository<StopPayment, Long> {
    List<StopPayment> findByAcctIdAndStsCdAndExpDtAfter(Long acctId, String stsCd, LocalDateTime now);
}

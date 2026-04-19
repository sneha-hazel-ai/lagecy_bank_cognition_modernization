package com.legacybank.repository;

import com.legacybank.model.Alert;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;

public interface AlertRepository extends MongoRepository<Alert, Long> {
    List<Alert> findByStsCd(String stsCd);
    long countByStsCd(String stsCd);
}

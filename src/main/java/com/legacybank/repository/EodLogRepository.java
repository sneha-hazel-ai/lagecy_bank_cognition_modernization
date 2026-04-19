package com.legacybank.repository;

import com.legacybank.model.EodLog;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;

public interface EodLogRepository extends MongoRepository<EodLog, Long> {
    List<EodLog> findAllByOrderByBusDtDesc();
}

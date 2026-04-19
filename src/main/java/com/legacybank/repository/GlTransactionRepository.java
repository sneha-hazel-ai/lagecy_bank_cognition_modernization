package com.legacybank.repository;

import com.legacybank.model.GlTransaction;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.time.LocalDateTime;
import java.util.List;

public interface GlTransactionRepository extends MongoRepository<GlTransaction, Long> {
    List<GlTransaction> findByGlIdOrderByTxnDtDesc(Long glId);
    List<GlTransaction> findByGlIdAndTxnDtBetweenOrderByTxnDtDesc(Long glId, LocalDateTime from, LocalDateTime to);
}

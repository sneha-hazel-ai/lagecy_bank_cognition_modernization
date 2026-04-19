package com.legacybank.repository;

import com.legacybank.model.FeeTransaction;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.data.mongodb.repository.Query;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

public interface FeeTransactionRepository extends MongoRepository<FeeTransaction, Long> {
    List<FeeTransaction> findByAcctIdOrderByFeeDtDesc(Long acctId);

    @Query("{ 'acctId': ?0, 'waived': 'N', 'feeDt': { $gte: ?1 }, 'feeAmt': { $gt: 0 } }")
    List<FeeTransaction> findUnwaivedFeesAfterDate(Long acctId, LocalDateTime since);

    @Query("{ 'acctId': ?0, 'waived': 'N', 'feeDt': { $gte: ?1, $lte: ?2 }, 'feeAmt': { $gt: 0 } }")
    List<FeeTransaction> findUnwaivedFeesBetween(Long acctId, LocalDateTime from, LocalDateTime to);
}

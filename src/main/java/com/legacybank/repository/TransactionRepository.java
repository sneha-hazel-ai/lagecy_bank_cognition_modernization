package com.legacybank.repository;

import com.legacybank.model.Transaction;
import org.springframework.data.domain.Sort;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.data.mongodb.repository.Query;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

public interface TransactionRepository extends MongoRepository<Transaction, Long> {
    List<Transaction> findByAcctIdOrderByTxnDtDescTxnIdDesc(Long acctId);

    @Query("{ 'acctId': ?0, 'txnDt': { $gte: ?1, $lte: ?2 } }")
    List<Transaction> findByAcctIdAndTxnDtBetween(Long acctId, LocalDateTime from, LocalDateTime to, Sort sort);

    @Query("{ 'acctId': ?0, 'stsCd': 'POSTED', 'txnDt': { $gte: ?1, $lte: ?2 } }")
    List<Transaction> findPostedByAcctIdAndDateRange(Long acctId, LocalDateTime from, LocalDateTime to);

    @Query("{ 'batchId': ?0, 'stsCd': 'PENDING' }")
    List<Transaction> findPendingByBatchId(Long batchId);

    @Query("{ 'stsCd': 'PENDING', 'txnAmt': { $lt: 0 }, 'txnDt': { $lt: ?0 } }")
    List<Transaction> findPendingNegativeBeforeDate(LocalDateTime date);

    @Query("{ 'acctId': ?0, 'stsCd': 'POSTED', 'txnTyp': { $in: ['CASH_DEP', 'CASH_WD', 'DEP', 'WD'] }, " +
           "'txnDt': { $gte: ?1, $lte: ?2 } }")
    List<Transaction> findCashTransactionsForDate(Long acctId, LocalDateTime startOfDay, LocalDateTime endOfDay);

    @Query("{ 'stsCd': 'POSTED', 'txnDt': { $gte: ?0, $lte: ?1 } }")
    List<Transaction> findPostedTransactionsForDate(LocalDateTime startOfDay, LocalDateTime endOfDay);

    long countByStsCdAndTxnDtBetween(String stsCd, LocalDateTime from, LocalDateTime to);
}

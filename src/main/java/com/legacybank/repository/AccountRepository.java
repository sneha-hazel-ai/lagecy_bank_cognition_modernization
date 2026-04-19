package com.legacybank.repository;

import com.legacybank.model.Account;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.data.mongodb.repository.Query;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

public interface AccountRepository extends MongoRepository<Account, Long> {
    Optional<Account> findByAcctNo(String acctNo);
    List<Account> findByCustIdOrderByAcctTypAscAcctNoAsc(Long custId);
    List<Account> findByCustIdAndStsCd(Long custId, String stsCd);
    long countByCustIdAndStsCd(Long custId, String stsCd);
    List<Account> findByBrIdAndStsCd(Long brId, String stsCd);
    List<Account> findByStsCdAndAcctTypIn(String stsCd, List<String> acctTypes);

    @Query("{ 'stsCd': 'ACTIVE', 'intRt': { $gt: 0 }, 'acctTyp': { $in: ['SAV', 'MMA', 'CD'] } }")
    List<Account> findActiveInterestBearingAccounts();

    @Query("{ 'stsCd': 'ACTIVE', 'lastTxnDt': { $lt: ?0 } }")
    List<Account> findPotentiallyDormantAccounts(LocalDateTime cutoffDate);

    @Query("{ 'stsCd': 'DORMANT', 'lastTxnDt': { $lt: ?0 }, 'curBal': { $gt: 0 } }")
    List<Account> findEscheatableAccounts(LocalDateTime cutoffDate);

    @Query("{ 'curBal': { $lt: 0 }, 'stsCd': 'ACTIVE', 'lastTxnDt': { $lt: ?0 } }")
    List<Account> findExtendedOverdraftAccounts(LocalDateTime cutoffDate);
}

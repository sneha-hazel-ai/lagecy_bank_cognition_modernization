package com.legacybank.repository;

import com.legacybank.model.AccountHold;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.time.LocalDateTime;
import java.util.List;

public interface AccountHoldRepository extends MongoRepository<AccountHold, Long> {
    List<AccountHold> findByAcctIdAndStsCd(Long acctId, String stsCd);
    long countByAcctIdAndStsCd(Long acctId, String stsCd);
    List<AccountHold> findByAcctIdAndStsCdAndExpDtBefore(Long acctId, String stsCd, LocalDateTime expDt);
    List<AccountHold> findByAcctIdAndHoldTypAndStsCd(Long acctId, String holdTyp, String stsCd);
}

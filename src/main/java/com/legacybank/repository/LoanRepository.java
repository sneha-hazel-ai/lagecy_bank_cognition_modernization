package com.legacybank.repository;

import com.legacybank.model.Loan;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.data.mongodb.repository.Query;

import java.util.List;

public interface LoanRepository extends MongoRepository<Loan, Long> {
    List<Loan> findByCustIdOrderByLoanTypAscLoanNoAsc(Long custId);
    List<Loan> findByCustIdAndStsCd(Long custId, String stsCd);
    long countByCustIdAndStsCd(Long custId, String stsCd);
    List<Loan> findByStsCdIn(List<String> statuses);

    @Query("{ 'stsCd': 'DELINQUENT', 'dlqDays': { $gte: 15 } }")
    List<Loan> findDelinquentForLateFees();

    @Query("{ 'stsCd': { $in: ['ACTIVE', 'DELINQUENT'] } }")
    List<Loan> findActiveAndDelinquent();

    List<Loan> findByBrIdAndStsCdIn(Long brId, List<String> statuses);
}

package com.legacybank.repository;

import com.legacybank.model.LoanPayment;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;

public interface LoanPaymentRepository extends MongoRepository<LoanPayment, Long> {
    List<LoanPayment> findByLoanIdOrderByPmtDtDesc(Long loanId);
}

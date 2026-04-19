package com.legacybank.repository;

import com.legacybank.model.Customer;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.data.mongodb.repository.Query;

import java.util.List;
import java.util.Optional;

public interface CustomerRepository extends MongoRepository<Customer, Long> {
    Optional<Customer> findBySsnTinAndStsCdNot(String ssnTin, String stsCd);
    long countBySsnTinAndStsCdNot(String ssnTin, String stsCd);
    List<Customer> findByBrIdAndStsCd(Long brId, String stsCd);

    @Query("{ $and: [ " +
           "{ $or: [ { $expr: { $eq: [?0, null] } }, { 'lastNm': { $regex: ?0, $options: 'i' } } ] }, " +
           "{ $or: [ { $expr: { $eq: [?1, null] } }, { 'frstNm': { $regex: ?1, $options: 'i' } } ] }, " +
           "{ $or: [ { $expr: { $eq: [?2, null] } }, { 'ssnTin': ?2 } ] }, " +
           "{ $or: [ { $expr: { $eq: [?3, null] } }, { 'phHm': { $regex: ?3 } }, { 'phWk': { $regex: ?3 } }, { 'phMb': { $regex: ?3 } } ] }, " +
           "{ 'stsCd': { $ne: 'CLOSED' } } " +
           "] }")
    List<Customer> searchCustomers(String lastNm, String frstNm, String ssnTin, String ph);
}

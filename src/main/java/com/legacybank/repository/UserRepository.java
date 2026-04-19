package com.legacybank.repository;

import com.legacybank.model.BankUser;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;

public interface UserRepository extends MongoRepository<BankUser, String> {
    List<BankUser> findByIsActiveOrderByUsrNm(String isActive);
}

package com.legacybank.repository;

import com.legacybank.model.Product;
import org.springframework.data.mongodb.repository.MongoRepository;

import java.util.List;
import java.util.Optional;

public interface ProductRepository extends MongoRepository<Product, Long> {
    Optional<Product> findByProdCd(String prodCd);
    Optional<Product> findByProdIdAndIsActive(Long prodId, String isActive);
    List<Product> findByProdTypAndIsActive(String prodTyp, String isActive);
    Optional<Product> findFirstByProdTypAndIsActive(String prodTyp, String isActive);
}

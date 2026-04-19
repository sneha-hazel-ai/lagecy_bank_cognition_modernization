package com.legacybank.repository;

import com.legacybank.model.AuditLog;
import org.springframework.data.mongodb.repository.MongoRepository;
import org.springframework.data.mongodb.repository.Query;

import java.time.LocalDateTime;
import java.util.List;

public interface AuditLogRepository extends MongoRepository<AuditLog, Long> {
    List<AuditLog> findByTblNmAndRecId(String tblNm, Long recId);

    @Query("{ 'tblNm': 'BNK_USR', 'actCd': { $regex: '^LOGIN' }, " +
           "'actDesc': { $regex: ?0 }, 'audDt': { $gte: ?1 } }")
    List<AuditLog> findLoginHistory(String usrPattern, LocalDateTime since);
}

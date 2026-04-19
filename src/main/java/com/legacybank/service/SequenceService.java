package com.legacybank.service;

import com.legacybank.model.DatabaseSequence;
import org.springframework.data.mongodb.core.FindAndModifyOptions;
import org.springframework.data.mongodb.core.MongoOperations;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.stereotype.Service;

@Service
public class SequenceService {

    private final MongoOperations mongoOperations;

    public SequenceService(MongoOperations mongoOperations) {
        this.mongoOperations = mongoOperations;
    }

    public long getNextSequence(String seqName) {
        DatabaseSequence counter = mongoOperations.findAndModify(
                Query.query(Criteria.where("_id").is(seqName)),
                new Update().inc("seq", 1),
                FindAndModifyOptions.options().returnNew(true).upsert(true),
                DatabaseSequence.class);
        return counter != null ? counter.getSeq() : 1;
    }

    public long getNextSequence(String seqName, long startWith) {
        DatabaseSequence existing = mongoOperations.findOne(
                Query.query(Criteria.where("_id").is(seqName)),
                DatabaseSequence.class);
        if (existing == null) {
            DatabaseSequence seq = new DatabaseSequence();
            seq.setId(seqName);
            seq.setSeq(startWith);
            mongoOperations.save(seq);
            return startWith;
        }
        return getNextSequence(seqName);
    }

    public long nextCustId() { return getNextSequence("seq_cust_id", 100001); }
    public long nextAcctId() { return getNextSequence("seq_acct_id", 200001); }
    public long nextTxnId() { return getNextSequence("seq_txn_id"); }
    public long nextLoanId() { return getNextSequence("seq_loan_id", 300001); }
    public long nextPmtId() { return getNextSequence("seq_pmt_id"); }
    public long nextGlTxnId() { return getNextSequence("seq_gl_txn_id"); }
    public long nextWireId() { return getNextSequence("seq_wire_id"); }
    public long nextAudId() { return getNextSequence("seq_aud_id"); }
    public long nextHoldId() { return getNextSequence("seq_hold_id"); }
    public long nextFeeId() { return getNextSequence("seq_fee_id"); }
    public long nextCdId() { return getNextSequence("seq_cd_id"); }
    public long nextStopId() { return getNextSequence("seq_stop_id"); }
    public long nextAlertId() { return getNextSequence("seq_alert_id"); }
    public long nextEodId() { return getNextSequence("seq_eod_id"); }
}

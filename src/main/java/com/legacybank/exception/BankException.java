package com.legacybank.exception;

public class BankException extends RuntimeException {

    private final int errorCode;

    public BankException(int errorCode, String message) {
        super(message);
        this.errorCode = errorCode;
    }

    public int getErrorCode() {
        return errorCode;
    }
}

package com.thehub;

/** A database operation failed. It keeps the original SQLException as its cause. */
public class DataAccessException extends RuntimeException {

    public DataAccessException(String message, Throwable cause) {
        super(message, cause);
    }
}

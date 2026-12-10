package com.thehub;

import java.time.LocalDateTime;

/** The room or desk is already booked for that hour, so the database refused the booking. */
public class DoubleBookingException extends RuntimeException {

    public DoubleBookingException(int resourceId, LocalDateTime hourStart, Throwable cause) {
        super("Resource " + resourceId + " is already booked for the hour starting "
                + hourStart, cause);
    }
}

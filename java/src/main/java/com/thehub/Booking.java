package com.thehub;

import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;

/**
 * One member holding one room or desk for one whole hour: one row of the booking table.
 *
 * @param bookingId  the database key, or null for a booking not saved yet
 * @param memberId   who booked
 * @param resourceId the room or desk
 * @param hourStart  the start of the hour, always on the hour (MODEL.md #5)
 */
public record Booking(Integer bookingId, int memberId, int resourceId, LocalDateTime hourStart) {

    public Booking {
        if (hourStart == null || !hourStart.equals(hourStart.truncatedTo(ChronoUnit.HOURS))) {
            throw new IllegalArgumentException("A booking must start on the hour: " + hourStart);
        }
    }
}

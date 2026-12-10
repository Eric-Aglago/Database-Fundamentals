package com.thehub;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.LocalDateTime;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** Needs hub_lab loaded with sql/01_schema.sql and sql/02_seed.sql. */
class BookingDaoTest {

    private static final String TEST_EMAIL = "booking.dao.test@example.com";
    private static final int MANAGER_STAFF_ID = 1;
    private static final int ROOM_A_ID = 1;
    private static final int DESK_2_ID = 4;
    private static final LocalDateTime NII_ROOM_A_HOUR = LocalDateTime.of(2025, 2, 20, 11, 0);
    private static final LocalDateTime FREE_HOUR = LocalDateTime.of(2031, 1, 7, 9, 0);

    private final Database database = new Database();
    private final MemberDao members = new MemberDao(database);
    private final BookingDao bookings = new BookingDao(database, MANAGER_STAFF_ID);
    private Member testMember;

    @BeforeEach
    void createTestMember() {
        testMember = members.create(new Member(null, "Booking Tester", TEST_EMAIL, null));
    }

    @AfterEach
    void removeTestMember() {
        bookings.findByMember(testMember.memberId())
                .forEach(booking -> bookings.delete(booking.bookingId()));
        members.delete(testMember.memberId());
    }

    @Test
    void createdBookingCanBeReadBack() {
        Booking created = bookings.create(newBooking(DESK_2_ID, FREE_HOUR));

        assertEquals(FREE_HOUR, bookings.findById(created.bookingId()).orElseThrow().hourStart());
    }

    @Test
    void doubleBookingIsRefused() {
        Booking clash = newBooking(ROOM_A_ID, NII_ROOM_A_HOUR);

        assertThrows(DoubleBookingException.class, () -> bookings.create(clash));
    }

    @Test
    void updateMovesTheBooking() {
        Booking created = bookings.create(newBooking(DESK_2_ID, FREE_HOUR));
        LocalDateTime nextHour = FREE_HOUR.plusHours(1);

        bookings.update(new Booking(created.bookingId(), testMember.memberId(), DESK_2_ID,
                nextHour));

        assertEquals(nextHour, bookings.findById(created.bookingId()).orElseThrow().hourStart());
    }

    @Test
    void deleteRemovesTheBooking() {
        Booking created = bookings.create(newBooking(DESK_2_ID, FREE_HOUR));

        bookings.delete(created.bookingId());

        assertTrue(bookings.findById(created.bookingId()).isEmpty());
    }

    @Test
    void halfHourStartIsRefused() {
        assertThrows(IllegalArgumentException.class,
                () -> newBooking(DESK_2_ID, FREE_HOUR.plusMinutes(30)));
    }

    private Booking newBooking(int resourceId, LocalDateTime hourStart) {
        return new Booking(null, testMember.memberId(), resourceId, hourStart);
    }
}

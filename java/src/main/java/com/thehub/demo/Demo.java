package com.thehub.demo;

import com.thehub.Booking;
import com.thehub.BookingDao;
import com.thehub.DataAccessException;
import com.thehub.Database;
import com.thehub.DoubleBookingException;
import com.thehub.Member;
import com.thehub.MemberDao;
import java.time.LocalDateTime;
import java.util.logging.Level;
import java.util.logging.Logger;

/**
 * Runs every create, read, update and delete for members and bookings against hub_lab, then
 * removes everything it added. Load sql/01_schema.sql and sql/02_seed.sql first.
 */
public final class Demo {

    private static final Logger LOGGER = Logger.getLogger(Demo.class.getName());
    private static final int EXIT_FAILURE = 1;

    /** Ids from sql/02_seed.sql: staff 1 is the Manager, resources 1 and 2 are Rooms A and B. */
    private static final int MANAGER_STAFF_ID = 1;
    private static final int ROOM_A_ID = 1;
    private static final int ROOM_B_ID = 2;

    /** Nii's booking 44 already holds Room A at this hour (the clash in the old records). */
    private static final LocalDateTime NII_ROOM_A_HOUR = LocalDateTime.of(2025, 2, 20, 11, 0);
    private static final LocalDateTime DEMO_HOUR = LocalDateTime.of(2030, 3, 4, 10, 0);
    private static final String DEMO_EMAIL = "aoife.obrien@example.com";
    private static final String INJECTION_ATTEMPT = "' OR '1'='1";

    private final MemberDao members;
    private final BookingDao bookings;

    private Demo(Database database) {
        this.members = new MemberDao(database);
        this.bookings = new BookingDao(database, MANAGER_STAFF_ID);
    }

    public static void main(String[] args) {
        try {
            Database database = new Database();
            System.out.println("Connecting with " + database);
            new Demo(database).run();
        } catch (RuntimeException e) {
            LOGGER.log(Level.SEVERE, "The demo stopped: " + e.getMessage(), e);
            System.exit(EXIT_FAILURE);
        }
    }

    private void run() {
        removeLeftoverFromEarlierRun();
        Member member = createMember();
        try {
            readMembers(member);
            member = updateMember(member);
            Booking booking = moveBooking(createBooking(member));
            showDoubleBookingRefused(member);
            showMemberWithBookingCannotBeDeleted(member);
            deleteBooking(booking);
        } finally {
            deleteMember(member);
        }
        System.out.println();
        System.out.println("Demo finished. Everything it added has been removed.");
    }

    private Member createMember() {
        step("1. CREATE a member whose name contains a quote");
        Member member = members.create(new Member(null, "Aoife O'Brien", DEMO_EMAIL, null));
        show("Created", member);
        return member;
    }

    private void readMembers(Member member) {
        step("2. READ members");
        show("By id", members.findById(member.memberId()));
        show("By email typed in capitals", members.findByEmail("AOIFE.OBRIEN@EXAMPLE.COM"));
        show("Members in the database", members.findAll().size());
        show("By email " + INJECTION_ATTEMPT + " (injection attempt)",
                members.findByEmail(INJECTION_ATTEMPT));
    }

    private Member updateMember(Member member) {
        step("3. UPDATE the member's name");
        Member renamed = new Member(member.memberId(), "Aoife O'Brien-Mensah", member.email(),
                member.companyId());
        show("Updated", members.update(renamed));
        show("Read back", members.findById(member.memberId()));
        return renamed;
    }

    private Booking createBooking(Member member) {
        step("4. CREATE a booking for Room B");
        Booking booking = bookings.create(new Booking(null, member.memberId(), ROOM_B_ID,
                DEMO_HOUR));
        show("Created", booking);
        return booking;
    }

    private Booking moveBooking(Booking booking) {
        step("5. UPDATE the booking: move it one hour later");
        Booking moved = new Booking(booking.bookingId(), booking.memberId(),
                booking.resourceId(), DEMO_HOUR.plusHours(1));
        show("Updated", bookings.update(moved));
        show("Member's bookings", bookings.findByMember(booking.memberId()));
        return moved;
    }

    private void showDoubleBookingRefused(Member member) {
        step("6. DOUBLE BOOKING: Room A at " + NII_ROOM_A_HOUR + " already belongs to Nii");
        try {
            bookings.create(new Booking(null, member.memberId(), ROOM_A_ID, NII_ROOM_A_HOUR));
            show("FAIL", "the double booking was accepted");
        } catch (DoubleBookingException e) {
            show("Refused", e.getMessage());
        }
    }

    private void showMemberWithBookingCannotBeDeleted(Member member) {
        step("7. DELETE a member who still has a booking");
        try {
            members.delete(member.memberId());
            show("FAIL", "the member was deleted while a booking still pointed to them");
        } catch (DataAccessException e) {
            show("Refused", e.getMessage());
        }
    }

    private void deleteBooking(Booking booking) {
        step("8. DELETE the booking");
        show("Deleted", bookings.delete(booking.bookingId()));
        show("Find it again", bookings.findById(booking.bookingId()));
    }

    private void deleteMember(Member member) {
        step("9. DELETE the member (clean up)");
        bookings.findByMember(member.memberId())
                .forEach(leftover -> bookings.delete(leftover.bookingId()));
        show("Deleted", members.delete(member.memberId()));
        show("Find them again", members.findById(member.memberId()));
    }

    /** If an earlier run stopped half-way, its member would block this run's create. */
    private void removeLeftoverFromEarlierRun() {
        members.findByEmail(DEMO_EMAIL).ifPresent(this::deleteMember);
    }

    private static void step(String title) {
        System.out.println();
        System.out.println(title);
    }

    private static void show(String label, Object value) {
        System.out.println("   " + label + ": " + value);
    }
}

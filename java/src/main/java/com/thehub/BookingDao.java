package com.thehub;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

/**
 * Create, read, update and delete bookings.
 *
 * <p>The database, not Java, decides whether a slot is free: UNIQUE (resource_id, hour_start)
 * refuses a double booking. Checking in Java first would leave a gap between the check and
 * the insert where another booking could slip in.
 */
public final class BookingDao {

    /** PostgreSQL's error code for a broken UNIQUE constraint. */
    private static final String UNIQUE_VIOLATION = "23505";
    private static final String COLUMNS = "booking_id, member_id, resource_id, hour_start";

    private final Database database;
    private final int staffId;

    /**
     * @param staffId the staff member using the app. It is saved as created_by and in the
     *                audit log for every change made through this DAO.
     */
    public BookingDao(Database database, int staffId) {
        this.database = database;
        this.staffId = staffId;
    }

    /** Saves a new booking and returns it with its id. Refuses a slot that is taken. */
    public Booking create(Booking booking) {
        String sql = "INSERT INTO booking (member_id, resource_id, hour_start, created_by)"
                + " VALUES (?, ?, ?, ?) RETURNING " + COLUMNS;
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            tellAuditWhoIsActing(connection);
            statement.setInt(1, booking.memberId());
            statement.setInt(2, booking.resourceId());
            statement.setObject(3, booking.hourStart());
            statement.setInt(4, staffId);
            return readBookings(statement).get(0);
        } catch (SQLException e) {
            throw translate(e, booking);
        }
    }

    public Optional<Booking> findById(int bookingId) {
        String sql = "SELECT " + COLUMNS + " FROM booking WHERE booking_id = ?";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setInt(1, bookingId);
            return readBookings(statement).stream().findFirst();
        } catch (SQLException e) {
            throw new DataAccessException("Could not read booking " + bookingId, e);
        }
    }

    public List<Booking> findByMember(int memberId) {
        String sql = "SELECT " + COLUMNS + " FROM booking WHERE member_id = ?"
                + " ORDER BY hour_start";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setInt(1, memberId);
            return readBookings(statement);
        } catch (SQLException e) {
            throw new DataAccessException("Could not list bookings of member " + memberId, e);
        }
    }

    /** Moves a booking. Returns false if the id doesn't exist. Refuses a slot that is taken. */
    public boolean update(Booking booking) {
        String sql = "UPDATE booking SET member_id = ?, resource_id = ?, hour_start = ?"
                + " WHERE booking_id = ?";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            tellAuditWhoIsActing(connection);
            statement.setInt(1, booking.memberId());
            statement.setInt(2, booking.resourceId());
            statement.setObject(3, booking.hourStart());
            statement.setInt(4, booking.bookingId());
            return statement.executeUpdate() == 1;
        } catch (SQLException e) {
            throw translate(e, booking);
        }
    }

    /** Cancels a booking. Returns false if the id doesn't exist. The audit log keeps a copy. */
    public boolean delete(int bookingId) {
        String sql = "DELETE FROM booking WHERE booking_id = ?";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            tellAuditWhoIsActing(connection);
            statement.setInt(1, bookingId);
            return statement.executeUpdate() == 1;
        } catch (SQLException e) {
            throw new DataAccessException("Could not delete booking " + bookingId, e);
        }
    }

    /**
     * The audit trigger reads hub.staff_id. SET can't take a ? placeholder, but set_config
     * can. The setting lasts only as long as this connection, which closes after one operation.
     */
    private void tellAuditWhoIsActing(Connection connection) throws SQLException {
        String sql = "SELECT set_config('hub.staff_id', ?, false)";
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, String.valueOf(staffId));
            statement.execute();
        }
    }

    /**
     * booking_id is generated, so the only UNIQUE rule a booking can break is
     * booking_one_per_resource_hour: that error means a double booking.
     */
    private static RuntimeException translate(SQLException error, Booking booking) {
        if (UNIQUE_VIOLATION.equals(error.getSQLState())) {
            return new DoubleBookingException(booking.resourceId(), booking.hourStart(), error);
        }
        return new DataAccessException("Could not save booking " + booking, error);
    }

    private static List<Booking> readBookings(PreparedStatement statement)
            throws SQLException {
        List<Booking> bookings = new ArrayList<>();
        try (ResultSet rows = statement.executeQuery()) {
            while (rows.next()) {
                bookings.add(new Booking(
                        rows.getInt("booking_id"),
                        rows.getInt("member_id"),
                        rows.getInt("resource_id"),
                        rows.getObject("hour_start", LocalDateTime.class)));
            }
        }
        return bookings;
    }
}

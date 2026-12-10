package com.thehub;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

/**
 * Create, read, update and delete members. Every value goes into a ? placeholder, so a name
 * such as O'Brien is sent as data and can never change the SQL.
 */
public final class MemberDao {

    private static final String COLUMNS = "member_id, full_name, email, company_id";

    private final Database database;

    public MemberDao(Database database) {
        this.database = database;
    }

    /** Saves a new member and returns it with the id the database gave it. */
    public Member create(Member member) {
        String sql = "INSERT INTO member (full_name, email, company_id) VALUES (?, ?, ?)"
                + " RETURNING " + COLUMNS;
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, member.fullName());
            statement.setString(2, member.email());
            setNullableInt(statement, 3, member.companyId());
            return readMembers(statement).get(0);
        } catch (SQLException e) {
            throw new DataAccessException("Could not create member " + member.email(), e);
        }
    }

    public Optional<Member> findById(int memberId) {
        String sql = "SELECT " + COLUMNS + " FROM member WHERE member_id = ?";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setInt(1, memberId);
            return readMembers(statement).stream().findFirst();
        } catch (SQLException e) {
            throw new DataAccessException("Could not read member " + memberId, e);
        }
    }

    public Optional<Member> findByEmail(String email) {
        String sql = "SELECT " + COLUMNS + " FROM member WHERE email = lower(?)";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, email);
            return readMembers(statement).stream().findFirst();
        } catch (SQLException e) {
            throw new DataAccessException("Could not look up a member by email", e);
        }
    }

    public List<Member> findAll() {
        String sql = "SELECT " + COLUMNS + " FROM member ORDER BY member_id";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            return readMembers(statement);
        } catch (SQLException e) {
            throw new DataAccessException("Could not list members", e);
        }
    }

    /** Saves the member's name, email and company. Returns false if the id doesn't exist. */
    public boolean update(Member member) {
        String sql = "UPDATE member SET full_name = ?, email = ?, company_id = ?"
                + " WHERE member_id = ?";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, member.fullName());
            statement.setString(2, member.email());
            setNullableInt(statement, 3, member.companyId());
            statement.setInt(4, member.memberId());
            return statement.executeUpdate() == 1;
        } catch (SQLException e) {
            throw new DataAccessException("Could not update member " + member.memberId(), e);
        }
    }

    /**
     * Deletes the member. Returns false if the id doesn't exist. The database refuses (ON
     * DELETE RESTRICT) while the member still has bookings, plan history or invoices.
     */
    public boolean delete(int memberId) {
        String sql = "DELETE FROM member WHERE member_id = ?";
        try (Connection connection = database.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setInt(1, memberId);
            return statement.executeUpdate() == 1;
        } catch (SQLException e) {
            throw new DataAccessException("Could not delete member " + memberId
                    + " (they may still have bookings, plans or invoices)", e);
        }
    }

    private static List<Member> readMembers(PreparedStatement statement) throws SQLException {
        List<Member> members = new ArrayList<>();
        try (ResultSet rows = statement.executeQuery()) {
            while (rows.next()) {
                members.add(new Member(
                        rows.getInt("member_id"),
                        rows.getString("full_name"),
                        rows.getString("email"),
                        rows.getObject("company_id", Integer.class)));
            }
        }
        return members;
    }

    private static void setNullableInt(PreparedStatement statement, int position,
            Integer value) throws SQLException {
        if (value == null) {
            statement.setNull(position, Types.INTEGER);
        } else {
            statement.setInt(position, value);
        }
    }
}

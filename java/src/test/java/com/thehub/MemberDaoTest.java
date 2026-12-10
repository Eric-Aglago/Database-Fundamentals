package com.thehub;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

/** Needs hub_lab loaded with sql/01_schema.sql and sql/02_seed.sql. */
class MemberDaoTest {

    private static final String TEST_EMAIL = "member.dao.test@example.com";

    private final MemberDao members = new MemberDao(new Database());

    @AfterEach
    void removeTestMember() {
        members.findByEmail(TEST_EMAIL).ifPresent(member -> members.delete(member.memberId()));
    }

    @Test
    void nameWithQuoteIsStoredExactly() {
        Member created = members.create(new Member(null, "Aoife O'Brien", TEST_EMAIL, null));

        assertEquals("Aoife O'Brien",
                members.findById(created.memberId()).orElseThrow().fullName());
    }

    @Test
    void injectionAttemptFindsNobody() {
        assertTrue(members.findByEmail("' OR '1'='1").isEmpty());
    }

    @Test
    void updateChangesTheName() {
        Member created = members.create(new Member(null, "Old Name", TEST_EMAIL, null));

        members.update(new Member(created.memberId(), "New Name", TEST_EMAIL, null));

        assertEquals("New Name", members.findById(created.memberId()).orElseThrow().fullName());
    }

    @Test
    void deleteRemovesTheMember() {
        Member created = members.create(new Member(null, "Test Member", TEST_EMAIL, null));

        members.delete(created.memberId());

        assertTrue(members.findById(created.memberId()).isEmpty());
    }

    @Test
    void emailWithoutAtSignIsRefused() {
        assertThrows(IllegalArgumentException.class,
                () -> new Member(null, "Test Member", "not-an-email", null));
    }
}

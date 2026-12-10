package com.thehub;

import java.util.Locale;

/**
 * A member of The Hub: one row of the member table.
 *
 * @param memberId  the database key, or null for a member not saved yet
 * @param fullName  the member's name, or null when it is not known yet (MODEL.md #10)
 * @param email     the business identifier, kept in lower case (MODEL.md #1)
 * @param companyId the member's company, or null for a freelancer (MODEL.md #2)
 */
public record Member(Integer memberId, String fullName, String email, Integer companyId) {

    public Member {
        if (email == null || email.strip().indexOf('@') < 1) {
            throw new IllegalArgumentException("Not an email address: " + email);
        }
        if (fullName != null && fullName.isBlank()) {
            throw new IllegalArgumentException("A name cannot be blank; use null if unknown");
        }
        email = email.strip().toLowerCase(Locale.ROOT);
    }
}

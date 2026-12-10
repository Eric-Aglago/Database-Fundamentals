-- =====================================================================
-- The Hub Coworking: physical schema (PostgreSQL 17)
-- Follows the logical ERD in MODEL.md. Run this file first.
--
-- Safe to re-run: it drops and rebuilds only the tables listed below,
-- in the public schema. It never touches the raw.* tables.
--
-- Date periods (valid_from, valid_to) are half-open: [valid_from, valid_to).
-- valid_to is the first day the row no longer applies; NULL means "still current".
-- Example: Bright was RESIDENT [2025-01-01, 2025-01-15), then STUDIO from 2025-01-15.
-- =====================================================================

-- btree_gist lets one exclusion constraint mix "=" on a normal column with
-- "overlaps" on a date range. We need it to stop overlapping periods.
CREATE EXTENSION IF NOT EXISTS btree_gist;

DROP TABLE IF EXISTS audit_log, member_note, invoice, booking, resource,
                     membership, plan_service, plan_price, plan, member,
                     company, staff CASCADE;
DROP FUNCTION IF EXISTS audit_row_change() CASCADE;


-- ---------------------------------------------------------------------
-- STAFF: the people who run The Hub. Changes are linked to a staff row,
-- not typed as a name (ambiguity log #14).
-- ---------------------------------------------------------------------
CREATE TABLE staff (
    staff_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name      text NOT NULL CHECK (btrim(name) <> ''),
    role      text NOT NULL CHECK (role IN ('MANAGER', 'FRONT_DESK'))
);


-- ---------------------------------------------------------------------
-- COMPANY: stored once, so a member's company can't be spelled two ways.
-- "Freelance" is NOT a company (ambiguity log #2).
-- ---------------------------------------------------------------------
CREATE TABLE company (
    company_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name        text NOT NULL UNIQUE CHECK (btrim(name) <> ''),
    CHECK (lower(name) <> 'freelance')
);


-- ---------------------------------------------------------------------
-- MEMBER: one row per person. Email is the business identifier,
-- member_id is the key so an email change doesn't break history (#1).
-- ---------------------------------------------------------------------
CREATE TABLE member (
    member_id   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name   text NULL,     -- NULL allowed: Efua's name is not known yet (#10)
    email       text NOT NULL
                CHECK (email = lower(email))      -- always stored in lower case (#1)
                CHECK (email LIKE '_%@_%._%'),    -- basic shape check
    company_id  integer NULL   -- NULL = freelancer (#2)
                REFERENCES company (company_id)
                -- RESTRICT: a company with members can't be deleted; otherwise its
                -- members would silently turn into freelancers.
                ON DELETE RESTRICT
                -- RESTRICT: company_id is a generated number and never changes.
                ON UPDATE RESTRICT,
    created_at  timestamp NOT NULL DEFAULT now()
);
-- Belt and braces: even if the CHECK above were dropped, two emails that differ
-- only in case (LINDA@... vs linda@...) can never both exist.
CREATE UNIQUE INDEX member_email_lower_uk ON member (lower(email));


-- ---------------------------------------------------------------------
-- PLAN: what a member pays for (FLEX, RESIDENT, STUDIO, VIRTUAL).
-- ---------------------------------------------------------------------
CREATE TABLE plan (
    plan_code  text PRIMARY KEY CHECK (plan_code ~ '^[A-Z_]+$'),
    name       text NOT NULL,
    plan_kind  text NOT NULL CHECK (plan_kind IN ('PHYSICAL', 'VIRTUAL'))
);


-- ---------------------------------------------------------------------
-- PLAN_PRICE: price history. A price change adds a new row; old rows are
-- kept so old invoices still make sense (#15).
-- ---------------------------------------------------------------------
CREATE TABLE plan_price (
    plan_price_id        integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    plan_code            text NOT NULL
                         REFERENCES plan (plan_code)
                         -- RESTRICT: a plan with price history can't be deleted;
                         -- invoices depend on those prices.
                         ON DELETE RESTRICT
                         -- CASCADE: if a plan code is renamed, its prices follow it.
                         ON UPDATE CASCADE,
    monthly_fee_ghs      numeric(10,2) NOT NULL CHECK (monthly_fee_ghs >= 0),
    included_room_hours  integer       NOT NULL CHECK (included_room_hours >= 0),
    extra_room_hour_ghs  numeric(10,2) NOT NULL CHECK (extra_room_hour_ghs >= 0),
    valid_from           date NOT NULL,
    valid_to             date NULL,   -- NULL = current price
    CHECK (valid_to IS NULL OR valid_to > valid_from),
    -- A plan can't have two prices on the same day.
    CONSTRAINT plan_price_no_overlap EXCLUDE USING gist (
        plan_code WITH =,
        daterange(valid_from, valid_to, '[)') WITH &&
    )
);


-- ---------------------------------------------------------------------
-- PLAN_SERVICE: what each plan includes. The virtual office is just a
-- plan with BUSINESS_ADDRESS + MAIL_HANDLING and no DESK_ACCESS.
-- ---------------------------------------------------------------------
CREATE TABLE plan_service (
    plan_code     text NOT NULL
                  REFERENCES plan (plan_code)
                  -- CASCADE: services are part of the plan's definition and mean
                  -- nothing without it. (Plans with prices are protected anyway.)
                  ON DELETE CASCADE
                  -- CASCADE: if a plan code is renamed, its services follow it.
                  ON UPDATE CASCADE,
    service_code  text NOT NULL
                  CHECK (service_code IN ('DESK_ACCESS', 'BUSINESS_ADDRESS', 'MAIL_HANDLING')),
    PRIMARY KEY (plan_code, service_code)
);


-- ---------------------------------------------------------------------
-- MEMBERSHIP: plan history. A plan change ends the old row (valid_to)
-- and adds a new one. Rows are never overwritten (#7).
-- ---------------------------------------------------------------------
CREATE TABLE membership (
    membership_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id      integer NOT NULL
                   REFERENCES member (member_id)
                   -- RESTRICT: plan history explains past invoices; it must not
                   -- disappear because a member was deleted.
                   ON DELETE RESTRICT
                   -- RESTRICT: member_id is a generated number and never changes.
                   ON UPDATE RESTRICT,
    plan_code      text NOT NULL
                   REFERENCES plan (plan_code)
                   -- RESTRICT: a plan that members have held can't be deleted.
                   ON DELETE RESTRICT
                   -- CASCADE: if a plan code is renamed, memberships follow it.
                   ON UPDATE CASCADE,
    valid_from     date NOT NULL,
    valid_to       date NULL,   -- NULL = current plan
    changed_by     integer NULL -- NULL = loaded from the old records, author unknown
                   REFERENCES staff (staff_id)
                   -- RESTRICT: staff who made changes can't be deleted, so the
                   -- history always shows who did it.
                   ON DELETE RESTRICT
                   ON UPDATE RESTRICT,
    CHECK (valid_to IS NULL OR valid_to > valid_from),
    -- A member is on exactly one plan at a time: periods can't overlap.
    CONSTRAINT membership_no_overlap EXCLUDE USING gist (
        member_id WITH =,
        daterange(valid_from, valid_to, '[)') WITH &&
    )
);


-- ---------------------------------------------------------------------
-- RESOURCE: anything that can be booked.
-- ---------------------------------------------------------------------
CREATE TABLE resource (
    resource_id    integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name           text NOT NULL UNIQUE,
    resource_type  text NOT NULL CHECK (resource_type IN ('ROOM', 'DESK'))
);


-- ---------------------------------------------------------------------
-- BOOKING: one member, one resource, one whole hour.
-- THE RULE: a room or desk can never be booked twice for the same hour.
-- ---------------------------------------------------------------------
CREATE TABLE booking (
    -- BY DEFAULT (not ALWAYS) so the seed can keep the original booking numbers.
    booking_id   integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    member_id    integer NOT NULL
                 REFERENCES member (member_id)
                 -- RESTRICT: bookings are billing evidence; a member who has
                 -- bookings can't be deleted.
                 ON DELETE RESTRICT
                 ON UPDATE RESTRICT,
    resource_id  integer NOT NULL
                 REFERENCES resource (resource_id)
                 -- RESTRICT: a room or desk with booking history can't be deleted.
                 ON DELETE RESTRICT
                 ON UPDATE RESTRICT,
    hour_start   timestamp NOT NULL,
    created_at   timestamp NOT NULL DEFAULT now(),
    created_by   integer NULL   -- NULL = loaded from the old records, author unknown
                 REFERENCES staff (staff_id)
                 -- RESTRICT: keep the author of every booking.
                 ON DELETE RESTRICT
                 ON UPDATE RESTRICT,
    -- Every booking starts exactly on the hour (no 11:30), so two bookings
    -- for the same resource either clash exactly or don't overlap at all (#5).
    CONSTRAINT booking_whole_hour CHECK (hour_start = date_trunc('hour', hour_start)),
    -- No double booking: one resource, one hour, one booking (#4).
    CONSTRAINT booking_one_per_resource_hour UNIQUE (resource_id, hour_start)
);


-- ---------------------------------------------------------------------
-- INVOICE: the monthly bill. It points to the exact price it was charged
-- at, so any past invoice can be explained (#9).
-- ---------------------------------------------------------------------
CREATE TABLE invoice (
    invoice_no        text PRIMARY KEY CHECK (invoice_no ~ '^INV-[0-9]+$'),
    member_id         integer NOT NULL
                      REFERENCES member (member_id)
                      -- RESTRICT: invoices are financial records; a member with
                      -- invoices can't be deleted.
                      ON DELETE RESTRICT
                      ON UPDATE RESTRICT,
    billing_month     date NOT NULL
                      -- stored as the 1st of the month, e.g. 2025-02-01
                      CHECK (billing_month = date_trunc('month', billing_month)::date),
    plan_price_id     integer NOT NULL
                      REFERENCES plan_price (plan_price_id)
                      -- RESTRICT: a price used on an invoice can never be deleted.
                      ON DELETE RESTRICT
                      ON UPDATE RESTRICT,
    extra_room_hours  integer NOT NULL DEFAULT 0 CHECK (extra_room_hours >= 0),
    amount_ghs        numeric(10,2) NOT NULL CHECK (amount_ghs >= 0),
    status            text NOT NULL CHECK (status IN ('ISSUED', 'PAID')),
    issued_at         timestamp NULL DEFAULT now(),  -- NULL = date not in the old records
    -- One invoice per member per month.
    CONSTRAINT invoice_one_per_member_month UNIQUE (member_id, billing_month)
);


-- ---------------------------------------------------------------------
-- MEMBER_NOTE: free-form notes ("brings a dog on Fridays").
-- ---------------------------------------------------------------------
CREATE TABLE member_note (
    note_id     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id   integer NOT NULL
                REFERENCES member (member_id)
                -- CASCADE: a note only describes its member; if the member is
                -- removed, their notes (personal data) go with them.
                ON DELETE CASCADE
                ON UPDATE RESTRICT,
    body        text NOT NULL CHECK (btrim(body) <> ''),
    created_at  timestamp NOT NULL DEFAULT now(),
    created_by  integer NULL   -- NULL = loaded from the old records
                REFERENCES staff (staff_id)
                -- RESTRICT: keep the author of every note.
                ON DELETE RESTRICT
                ON UPDATE RESTRICT
);


-- ---------------------------------------------------------------------
-- AUDIT_LOG: who changed what, when, before and after. Filled only by the
-- triggers below, never by hand.
-- ---------------------------------------------------------------------
CREATE TABLE audit_log (
    audit_id    bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name  text NOT NULL,
    row_key     text NOT NULL,
    action      text NOT NULL CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
    old_values  jsonb NULL,   -- NULL for INSERT
    new_values  jsonb NULL,   -- NULL for DELETE
    changed_by  integer NULL  -- NULL = no staff member was set (e.g. the seed load)
                REFERENCES staff (staff_id)
                -- RESTRICT: the audit trail must always point to a real person.
                ON DELETE RESTRICT
                ON UPDATE RESTRICT,
    changed_at  timestamp NOT NULL DEFAULT now(),
    CHECK (   (action = 'INSERT' AND old_values IS NULL     AND new_values IS NOT NULL)
           OR (action = 'UPDATE' AND old_values IS NOT NULL AND new_values IS NOT NULL)
           OR (action = 'DELETE' AND old_values IS NOT NULL AND new_values IS NULL))
);


-- ---------------------------------------------------------------------
-- Audit trigger. One function shared by all four audited tables.
-- Who made the change: the app runs   SET hub.staff_id = '1';
-- at the start of its session (or SET LOCAL inside a transaction).
-- TG_ARGV[0] is the name of the table's primary key column.
-- ---------------------------------------------------------------------
CREATE FUNCTION audit_row_change() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    v_staff  integer := nullif(current_setting('hub.staff_id', true), '')::integer;
    v_old    jsonb   := CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) END;
    v_new    jsonb   := CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) END;
BEGIN
    INSERT INTO audit_log (table_name, row_key, action, old_values, new_values, changed_by)
    VALUES (TG_TABLE_NAME,
            coalesce(v_new, v_old) ->> TG_ARGV[0],
            TG_OP, v_old, v_new, v_staff);
    RETURN NULL;   -- AFTER trigger: the return value is ignored
END;
$$;

CREATE TRIGGER booking_audit    AFTER INSERT OR UPDATE OR DELETE ON booking
    FOR EACH ROW EXECUTE FUNCTION audit_row_change('booking_id');
CREATE TRIGGER plan_price_audit AFTER INSERT OR UPDATE OR DELETE ON plan_price
    FOR EACH ROW EXECUTE FUNCTION audit_row_change('plan_price_id');
CREATE TRIGGER membership_audit AFTER INSERT OR UPDATE OR DELETE ON membership
    FOR EACH ROW EXECUTE FUNCTION audit_row_change('membership_id');
CREATE TRIGGER invoice_audit    AFTER INSERT OR UPDATE OR DELETE ON invoice
    FOR EACH ROW EXECUTE FUNCTION audit_row_change('invoice_no');

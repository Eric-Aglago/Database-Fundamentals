-- =====================================================================
-- The Hub Coworking: seed data. Run after 01_schema.sql.
--
-- How it works:
--   1. The four CSV files are copied, exactly as they are, into temporary
--      "staging" tables (stg_*). Nothing is cleaned yet.
--   2. Checks stop the load if the raw data disagrees with itself.
--   3. INSERT ... SELECT statements clean the data and load the real tables,
--      applying the decisions in MODEL.md (ambiguity log numbers in brackets).
--
-- Everything runs in one transaction: either all of it loads, or none of it.
-- Safe to re-run: it empties the tables first.
-- The staging tables disappear by themselves at COMMIT.
-- Messages (excluded bookings, row counts) appear in pgAdmin's Messages tab.
-- =====================================================================

BEGIN;

TRUNCATE audit_log, member_note, invoice, booking, resource, membership,
         plan_service, plan_price, plan, member, company, staff
         RESTART IDENTITY CASCADE;


-- ---------------------------------------------------------------------
-- 1. Staging: the raw CSV rows, all as text, no cleaning.
-- ---------------------------------------------------------------------
CREATE TEMP TABLE stg_bookings (
    booking_id text, member_name text, company text, member_email text,
    current_plan text, resource text, resource_type text,
    hour_starting text, member_notes text
) ON COMMIT DROP;

CREATE TEMP TABLE stg_invoices (
    invoice_no text, member_email text, month text, amount_ghs text, status text
) ON COMMIT DROP;

CREATE TEMP TABLE stg_plan_changes (
    member_email text, old_plan text, new_plan text, changed_on text, changed_by text
) ON COMMIT DROP;

CREATE TEMP TABLE stg_plans (
    plan text, monthly_fee_ghs text, included_room_hours text, extra_room_hour_ghs text
) ON COMMIT DROP;

-- data/bookings.csv
INSERT INTO stg_bookings VALUES
    ('1', 'Bright Asare', 'Volta Labs', 'bright@voltalabs.com', 'STUDIO', 'Room B', 'ROOM', '2025-02-03 09:00', NULL),
    ('2', 'Bright Asare', 'Volta Labs', 'bright@voltalabs.com', 'STUDIO', 'Room B', 'ROOM', '2025-02-03 13:00', NULL),
    ('3', 'Kojo Anane', 'Freelance', 'kojo.anane@example.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-04 13:00', 'Brings a dog on Fridays (approved)'),
    ('4', 'Bright Asare', 'Volta Labs', 'bright@voltalabs.com', 'STUDIO', 'Room B', 'ROOM', '2025-02-04 14:00', NULL),
    ('5', 'Linda Owusu', 'Owusu & Co', 'linda@owusuco.com', 'RESIDENT', 'Room B', 'ROOM', '2025-02-04 15:00', 'Invoice to the company, attention accounts'),
    ('6', 'Linda Owusu', 'Owusu & Co', 'linda@owusuco.com', 'RESIDENT', 'Desk 1', 'DESK', '2025-02-05 12:00', 'Invoice to the company, attention accounts'),
    ('7', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Room A', 'ROOM', '2025-02-05 16:00', 'Prefers the window desk'),
    ('8', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-06 14:00', 'Prefers the window desk'),
    ('9', 'Kojo Anane', 'Freelance', 'kojo.anane@example.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-06 15:00', 'Brings a dog on Fridays (approved)'),
    ('10', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Room A', 'ROOM', '2025-02-07 11:00', 'Prefers the window desk'),
    ('11', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-07 16:00', 'Prefers the window desk'),
    ('12', 'Kojo Anane', 'Freelance', 'kojo.anane@example.com', 'FLEX', 'Desk 3', 'DESK', '2025-02-10 10:00', 'Brings a dog on Fridays (approved)'),
    ('13', 'Linda Owusu', 'Owusu & Co', 'linda@owusuco.com', 'RESIDENT', 'Room A', 'ROOM', '2025-02-10 12:00', 'Invoice to the company, attention accounts'),
    ('14', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Desk 3', 'DESK', '2025-02-10 13:00', 'Needs a quiet room for client calls'),
    ('15', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-10 14:00', 'Prefers the window desk'),
    ('16', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Room B', 'ROOM', '2025-02-10 15:00', 'Prefers the window desk'),
    ('17', 'Zainab Musah', 'Sahel Foods', 'zainab@sahelfoods.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-10 16:00', NULL),
    ('18', 'Zainab Musah', 'Sahel Foods', 'zainab@sahelfoods.com', 'FLEX', 'Desk 2', 'DESK', '2025-02-11 09:00', NULL),
    ('19', 'Zainab Musah', 'Sahel Foods', 'zainab@sahelfoods.com', 'FLEX', 'Room B', 'ROOM', '2025-02-11 12:00', NULL),
    ('20', 'Linda Owusu', 'Owusu & Co', 'linda@owusuco.com', 'RESIDENT', 'Room A', 'ROOM', '2025-02-11 14:00', 'Invoice to the company, attention accounts'),
    ('21', 'Zainab Musah', 'Sahel Foods', 'zainab@sahelfoods.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-11 16:00', NULL),
    ('22', 'Zainab Musah', 'Sahel Foods', 'zainab@sahelfoods.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-12 14:00', NULL),
    ('23', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Desk 1', 'DESK', '2025-02-12 15:00', 'Needs a quiet room for client calls'),
    ('24', 'Linda Owusu', 'Owusu & Co', 'linda@owusuco.com', 'RESIDENT', 'Room B', 'ROOM', '2025-02-13 11:00', 'Invoice to the company, attention accounts'),
    ('25', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Room B', 'ROOM', '2025-02-14 09:00', 'Prefers the window desk'),
    ('26', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Desk 1', 'DESK', '2025-02-14 12:00', 'Needs a quiet room for client calls'),
    ('27', 'Kojo Anane', 'Freelance', 'kojo.anane@example.com', 'FLEX', 'Room B', 'ROOM', '2025-02-14 13:00', 'Brings a dog on Fridays (approved)'),
    ('28', 'Bright Asare', 'Volta Labs', 'bright@voltalabs.com', 'STUDIO', 'Desk 2', 'DESK', '2025-02-17 14:00', NULL),
    ('29', 'Kojo Anane', 'Freelance', 'kojo.anane@example.com', 'FLEX', 'Room B', 'ROOM', '2025-02-19 11:00', 'Brings a dog on Fridays (approved)'),
    ('30', 'Zainab Musah', 'Sahel Foods', 'zainab@sahelfoods.com', 'FLEX', 'Desk 3', 'DESK', '2025-02-19 15:00', NULL),
    ('31', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Desk 2', 'DESK', '2025-02-20 11:00', 'Prefers the window desk'),
    ('32', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Desk 3', 'DESK', '2025-02-20 12:00', 'Prefers the window desk'),
    ('33', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Room B', 'ROOM', '2025-02-20 14:00', 'Needs a quiet room for client calls'),
    ('34', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Desk 3', 'DESK', '2025-02-21 11:00', 'Needs a quiet room for client calls'),
    ('35', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Room B', 'ROOM', '2025-02-21 13:00', 'Needs a quiet room for client calls'),
    ('36', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Desk 2', 'DESK', '2025-02-21 16:00', 'Needs a quiet room for client calls'),
    ('37', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Desk 2', 'DESK', '2025-02-24 09:00', 'Prefers the window desk'),
    ('38', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Desk 2', 'DESK', '2025-02-24 15:00', 'Needs a quiet room for client calls'),
    ('39', 'Linda Owusu', 'Owusu & Co', 'linda@owusuco.com', 'RESIDENT', 'Room A', 'ROOM', '2025-02-26 13:00', 'Invoice to the company, attention accounts'),
    ('40', 'Bright Asare', 'Volta Labs', 'bright@voltalabs.com', 'STUDIO', 'Room B', 'ROOM', '2025-02-26 16:00', NULL),
    ('41', 'Bright Asare', 'Volta Labs', 'bright@voltalabs.com', 'STUDIO', 'Desk 3', 'DESK', '2025-02-27 11:00', NULL),
    ('42', 'Naa Dedei', 'Freelance', 'naa.dedei@example.com', 'FLEX', 'Desk 1', 'DESK', '2025-02-27 15:00', 'Prefers the window desk'),
    ('43', 'Tunde Bello', 'Bello Logistics', 'tunde@bellologistics.com', 'RESIDENT', 'Room B', 'ROOM', '2025-02-05 10:00', 'Team of four, books Room B weekly'),
    ('44', 'Nii Armah', 'Armah Digital', 'nii@armahdigital.com', 'RESIDENT', 'Room A', 'ROOM', '2025-02-20 11:00', 'Needs a quiet room for client calls'),
    ('45', 'Zainab Musah', 'Sahel Foods', 'zainab@sahelfoods.com', 'FLEX', 'Room A', 'ROOM', '2025-02-20 11:00', NULL),
    ('46', 'Linda Owusu', NULL, 'LINDA@owusuco.com', 'RESIDENT', 'Desk 2', 'DESK', '2025-02-26 09:00', NULL);

-- data/invoices.csv
INSERT INTO stg_invoices VALUES
    ('INV-001', 'nii@armahdigital.com', '2025-01', '900', 'PAID'),
    ('INV-002', 'nii@armahdigital.com', '2025-02', '900', 'ISSUED'),
    ('INV-003', 'zainab@sahelfoods.com', '2025-01', '900', 'PAID'),
    ('INV-004', 'zainab@sahelfoods.com', '2025-02', '300', 'ISSUED'),
    ('INV-005', 'kojo.anane@example.com', '2025-01', '300', 'PAID'),
    ('INV-006', 'kojo.anane@example.com', '2025-02', '300', 'ISSUED'),
    ('INV-007', 'linda@owusuco.com', '2025-01', '900', 'PAID'),
    ('INV-008', 'linda@owusuco.com', '2025-02', '900', 'ISSUED'),
    ('INV-009', 'bright@voltalabs.com', '2025-01', '2000', 'PAID'),
    ('INV-010', 'bright@voltalabs.com', '2025-02', '2000', 'ISSUED'),
    ('INV-011', 'naa.dedei@example.com', '2025-01', '300', 'PAID'),
    ('INV-012', 'naa.dedei@example.com', '2025-02', '300', 'ISSUED'),
    ('INV-013', 'tunde@bellologistics.com', '2025-01', '900', 'PAID'),
    ('INV-014', 'tunde@bellologistics.com', '2025-02', '900', 'ISSUED'),
    ('INV-015', 'efua@greenghana.org', '2025-01', '2000', 'PAID'),
    ('INV-016', 'efua@greenghana.org', '2025-02', '2000', 'ISSUED');

-- data/plan_changes.csv
INSERT INTO stg_plan_changes VALUES
    ('zainab@sahelfoods.com', 'RESIDENT', 'FLEX', '2025-02-01', 'Manager'),
    ('bright@voltalabs.com', 'RESIDENT', 'STUDIO', '2025-01-15', 'Manager');

-- data/plans.csv
INSERT INTO stg_plans VALUES
    ('FLEX', '300', '4', '60'),
    ('RESIDENT', '900', '10', '50'),
    ('STUDIO', '2000', '30', '40');


-- ---------------------------------------------------------------------
-- 2. Checks on the raw data. Matching emails case-insensitively (#1),
--    each member must have one name, one company and one current plan.
--    An empty company (Linda, booking 46) is ignored, not a conflict (#3).
-- ---------------------------------------------------------------------
DO $$
DECLARE bad text;
BEGIN
    SELECT string_agg(e, ', ') INTO bad FROM (
        SELECT lower(btrim(member_email)) AS e
        FROM stg_bookings
        GROUP BY 1
        HAVING count(DISTINCT btrim(member_name)) > 1
            OR count(DISTINCT nullif(btrim(company), '')) > 1
            OR count(DISTINCT btrim(current_plan)) > 1
    ) x;
    IF bad IS NOT NULL THEN
        RAISE EXCEPTION 'Raw data disagrees with itself for: %', bad;
    END IF;
END $$;


-- ---------------------------------------------------------------------
-- 3. Load the real tables.
-- ---------------------------------------------------------------------

-- STAFF: the plan changes log only says "Manager" (#14). Her real name
-- can be filled in later; every change will still point to this row.
INSERT INTO staff (name, role) VALUES ('Manager', 'MANAGER');


-- COMPANY: each company once. "Freelance" and empty values are not
-- companies (#2, #3).
INSERT INTO company (name)
SELECT DISTINCT btrim(company)
FROM stg_bookings
WHERE nullif(btrim(company), '') IS NOT NULL
  AND lower(btrim(company)) <> 'freelance'
ORDER BY 1;


-- MEMBER: every email that appears in any file, in lower case (#1).
-- Efua only appears in invoices, so her name stays NULL (#10).
-- Freelancers get company_id NULL (#2).
INSERT INTO member (full_name, email, company_id)
SELECT
    (SELECT max(btrim(b.member_name))
       FROM stg_bookings b
      WHERE lower(btrim(b.member_email)) = e.email)          AS full_name,
    e.email,
    (SELECT max(c.company_id)
       FROM stg_bookings b
       JOIN company c ON c.name = btrim(b.company)
      WHERE lower(btrim(b.member_email)) = e.email)          AS company_id
FROM (
    SELECT lower(btrim(member_email)) AS email FROM stg_bookings
    UNION
    SELECT lower(btrim(member_email)) FROM stg_invoices
    UNION
    SELECT lower(btrim(member_email)) FROM stg_plan_changes
) e
ORDER BY e.email;


-- PLAN: the three plans in plans.csv, plus the new VIRTUAL office plan.
-- VIRTUAL has no price row yet: the business hasn't set its fee, and
-- inventing one would be wrong. Staff add it to plan_price when known.
INSERT INTO plan (plan_code, name, plan_kind)
SELECT btrim(plan), initcap(btrim(plan)), 'PHYSICAL'
FROM stg_plans;

INSERT INTO plan (plan_code, name, plan_kind)
VALUES ('VIRTUAL', 'Virtual Office', 'VIRTUAL');


-- PLAN_PRICE: today's prices, valid from 2025-01-01 (the earliest data, #7)
-- with no end date (still current).
INSERT INTO plan_price (plan_code, monthly_fee_ghs, included_room_hours,
                        extra_room_hour_ghs, valid_from, valid_to)
SELECT btrim(plan),
       monthly_fee_ghs::numeric,
       included_room_hours::integer,
       extra_room_hour_ghs::numeric,
       DATE '2025-01-01',
       NULL
FROM stg_plans;


-- PLAN_SERVICE: physical plans give a desk; the virtual office gives a
-- business address and mail handling, but no desk.
INSERT INTO plan_service (plan_code, service_code)
SELECT plan_code, 'DESK_ACCESS' FROM plan WHERE plan_kind = 'PHYSICAL'
UNION ALL
SELECT 'VIRTUAL', 'BUSINESS_ADDRESS'
UNION ALL
SELECT 'VIRTUAL', 'MAIL_HANDLING';


-- MEMBERSHIP (#7): everyone starts on 2025-01-01.
-- (a) Members with no plan change: their current plan, from 2025-01-01.
--     Efua has no bookings; her 2000 invoices are the STUDIO fee (#10).
INSERT INTO membership (member_id, plan_code, valid_from, valid_to, changed_by)
SELECT m.member_id, p.plan_code, DATE '2025-01-01', NULL, NULL
FROM member m
JOIN (
    SELECT DISTINCT lower(btrim(member_email)) AS email, btrim(current_plan) AS plan_code
    FROM stg_bookings
    UNION
    SELECT 'efua@greenghana.org', 'STUDIO'
) p ON p.email = m.email
WHERE m.email NOT IN (SELECT lower(btrim(member_email)) FROM stg_plan_changes);

-- (b) Members in the plan changes log: the old plan runs from 2025-01-01
--     until the change date; the new plan starts on the change date.
--     The change is linked to the Manager's staff row (#14).
WITH ch AS (
    SELECT lower(btrim(member_email)) AS email,
           btrim(old_plan)            AS old_plan,
           btrim(new_plan)            AS new_plan,
           changed_on::date           AS changed_on,
           row_number() OVER w        AS n,
           lead(changed_on::date) OVER w AS next_change
    FROM stg_plan_changes
    WINDOW w AS (PARTITION BY lower(btrim(member_email)) ORDER BY changed_on::date)
)
INSERT INTO membership (member_id, plan_code, valid_from, valid_to, changed_by)
SELECT m.member_id, ch.old_plan, DATE '2025-01-01', ch.changed_on, NULL
FROM ch JOIN member m ON m.email = ch.email
WHERE ch.n = 1
UNION ALL
SELECT m.member_id, ch.new_plan, ch.changed_on, ch.next_change,
       (SELECT staff_id FROM staff WHERE name = 'Manager')
FROM ch JOIN member m ON m.email = ch.email
ORDER BY 1, 3;


-- RESOURCE: each room and desk once.
INSERT INTO resource (name, resource_type)
SELECT DISTINCT btrim(resource), btrim(resource_type)
FROM stg_bookings
ORDER BY 2 DESC, 1;   -- rooms first, then desks


-- BOOKING (#4): when two bookings claim the same resource and hour, the one
-- entered first (lowest booking_id) is kept. This drops booking 45
-- (Zainab, Room A, 2025-02-20 11:00), which clashes with booking 44 (Nii).
-- The original booking numbers are kept so staff can trace them.
DO $$
DECLARE r record;
BEGIN
    FOR r IN
        SELECT b.booking_id, b.member_name, b.resource, b.hour_starting
        FROM stg_bookings b
        WHERE EXISTS (SELECT 1 FROM stg_bookings e
                      WHERE btrim(e.resource) = btrim(b.resource)
                        AND e.hour_starting::timestamp = b.hour_starting::timestamp
                        AND e.booking_id::integer < b.booking_id::integer)
    LOOP
        RAISE NOTICE 'Double booking NOT loaded, report to staff: booking % (%, %, %)',
                     r.booking_id, r.member_name, r.resource, r.hour_starting;
    END LOOP;
END $$;

INSERT INTO booking (booking_id, member_id, resource_id, hour_start, created_by)
SELECT b.booking_id::integer, m.member_id, r.resource_id, b.hour_starting::timestamp, NULL
FROM stg_bookings b
JOIN member   m ON m.email = lower(btrim(b.member_email))
JOIN resource r ON r.name  = btrim(b.resource)
WHERE NOT EXISTS (SELECT 1 FROM stg_bookings e
                  WHERE btrim(e.resource) = btrim(b.resource)
                    AND e.hour_starting::timestamp = b.hour_starting::timestamp
                    AND e.booking_id::integer < b.booking_id::integer)
ORDER BY b.booking_id::integer;

-- New bookings continue numbering after the highest loaded one.
SELECT setval(pg_get_serial_sequence('booking', 'booking_id'), max(booking_id))
FROM booking;


-- MEMBER_NOTE: each member's notes once, instead of repeated on every
-- booking row. Linda's "invoice to the company" stays a note (#13).
INSERT INTO member_note (member_id, body, created_by)
SELECT DISTINCT m.member_id, btrim(b.member_notes), NULL::integer
FROM stg_bookings b
JOIN member m ON m.email = lower(btrim(b.member_email))
WHERE nullif(btrim(b.member_notes), '') IS NOT NULL
ORDER BY 1;


-- INVOICE (#8, #9): each invoice is linked to the plan the member was on at
-- the END of the billing month, and to that plan's price on that day.
-- extra_room_hours is worked back from the amount: (amount - fee) / rate.
-- In this data every invoice equals the plan fee, so it is 0 for all.
-- issued_at is NULL because the old records don't say when it was issued.
INSERT INTO invoice (invoice_no, member_id, billing_month, plan_price_id,
                     extra_room_hours, amount_ghs, status, issued_at)
SELECT i.invoice_no,
       m.member_id,
       x.billing_month,
       pp.plan_price_id,
       ((i.amount_ghs::numeric - pp.monthly_fee_ghs) / pp.extra_room_hour_ghs)::integer,
       i.amount_ghs::numeric,
       upper(btrim(i.status)),
       NULL
FROM stg_invoices i
JOIN member m ON m.email = lower(btrim(i.member_email))
CROSS JOIN LATERAL (
    SELECT (i.month || '-01')::date AS billing_month,
           ((i.month || '-01')::date + INTERVAL '1 month - 1 day')::date AS month_end
) x
JOIN membership ms
  ON ms.member_id = m.member_id
 AND x.month_end >= ms.valid_from
 AND (ms.valid_to IS NULL OR x.month_end < ms.valid_to)
JOIN plan_price pp
  ON pp.plan_code = ms.plan_code
 AND x.month_end >= pp.valid_from
 AND (pp.valid_to IS NULL OR x.month_end < pp.valid_to)
ORDER BY i.invoice_no;


-- ---------------------------------------------------------------------
-- 4. Final checks. If any fails, the whole load is rolled back.
-- ---------------------------------------------------------------------
DO $$
DECLARE n integer;
BEGIN
    -- every raw invoice was loaded (none lost in the joins)
    IF (SELECT count(*) FROM invoice) <> (SELECT count(*) FROM stg_invoices) THEN
        RAISE EXCEPTION 'Some invoices could not be matched to a plan and price';
    END IF;

    -- every invoice is explained by its price: fee + extra hours x rate
    SELECT count(*) INTO n
    FROM invoice i JOIN plan_price pp USING (plan_price_id)
    WHERE i.amount_ghs <> pp.monthly_fee_ghs + i.extra_room_hours * pp.extra_room_hour_ghs;
    IF n > 0 THEN
        RAISE EXCEPTION '% invoice(s) do not match their plan price', n;
    END IF;

    -- every booking loaded except the double booking(s)
    IF (SELECT count(*) FROM booking) <>
       (SELECT count(DISTINCT (btrim(resource), hour_starting::timestamp)) FROM stg_bookings) THEN
        RAISE EXCEPTION 'Booking count is wrong';
    END IF;

    RAISE NOTICE 'Loaded: % staff, % companies, % members, % plans, % prices, % plan services, % memberships, % resources, % bookings, % notes, % invoices',
        (SELECT count(*) FROM staff), (SELECT count(*) FROM company),
        (SELECT count(*) FROM member), (SELECT count(*) FROM plan),
        (SELECT count(*) FROM plan_price), (SELECT count(*) FROM plan_service),
        (SELECT count(*) FROM membership), (SELECT count(*) FROM resource),
        (SELECT count(*) FROM booking), (SELECT count(*) FROM member_note),
        (SELECT count(*) FROM invoice);
END $$;

COMMIT;

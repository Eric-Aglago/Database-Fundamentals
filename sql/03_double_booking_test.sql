-- =====================================================================
-- The Hub Coworking: proof that the database refuses a double booking.
-- Run after 01_schema.sql and 02_seed.sql.
--
-- Each test tries a bad INSERT and catches the error, so the whole file runs
-- in one go. Results appear in pgAdmin's Messages tab as PASS or FAIL.
-- Everything is rolled back at the end, so the data is left unchanged.
--
-- To see the real red error in the live review, run one of the plain
-- INSERTs at the bottom of this file on its own (select it, then F5).
-- =====================================================================

BEGIN;

-- Test 1: re-enter booking 45. Zainab wants Room A on 2025-02-20 at 11:00,
-- but Nii (booking 44) already has it. Expected: refused by
-- booking_one_per_resource_hour (UNIQUE resource_id, hour_start).
DO $$
BEGIN
    INSERT INTO booking (member_id, resource_id, hour_start)
    VALUES ((SELECT member_id   FROM member   WHERE email = 'zainab@sahelfoods.com'),
            (SELECT resource_id FROM resource WHERE name  = 'Room A'),
            TIMESTAMP '2025-02-20 11:00');
    RAISE NOTICE 'Test 1 FAIL: the double booking was accepted';
EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'Test 1 PASS: same room, same hour refused -> %', SQLERRM;
END $$;

-- Test 2: book Room A at 11:30 on the same day. Without the whole-hour
-- rule this would overlap Nii's 11:00 booking without being caught.
-- Expected: refused by booking_whole_hour (CHECK).
DO $$
BEGIN
    INSERT INTO booking (member_id, resource_id, hour_start)
    VALUES ((SELECT member_id   FROM member   WHERE email = 'zainab@sahelfoods.com'),
            (SELECT resource_id FROM resource WHERE name  = 'Room A'),
            TIMESTAMP '2025-02-20 11:30');
    RAISE NOTICE 'Test 2 FAIL: the 11:30 booking was accepted';
EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'Test 2 PASS: half-hour start refused -> %', SQLERRM;
END $$;

-- Test 3: the same rule protects desks. Desk 1 on 2025-02-04 13:00 is
-- already Kojo's (booking 3). Expected: refused.
DO $$
BEGIN
    INSERT INTO booking (member_id, resource_id, hour_start)
    VALUES ((SELECT member_id   FROM member   WHERE email = 'naa.dedei@example.com'),
            (SELECT resource_id FROM resource WHERE name  = 'Desk 1'),
            TIMESTAMP '2025-02-04 13:00');
    RAISE NOTICE 'Test 3 FAIL: the double-booked desk was accepted';
EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'Test 3 PASS: same desk, same hour refused -> %', SQLERRM;
END $$;

-- Test 4: the rule is not too strict. Zainab CAN have Room A at 12:00
-- that day, because that hour is free. Expected: accepted.
DO $$
BEGIN
    INSERT INTO booking (member_id, resource_id, hour_start)
    VALUES ((SELECT member_id   FROM member   WHERE email = 'zainab@sahelfoods.com'),
            (SELECT resource_id FROM resource WHERE name  = 'Room A'),
            TIMESTAMP '2025-02-20 12:00');
    RAISE NOTICE 'Test 4 PASS: a free hour can still be booked';
EXCEPTION WHEN others THEN
    RAISE NOTICE 'Test 4 FAIL: a valid booking was refused -> %', SQLERRM;
END $$;

-- Show who holds Room A on 2025-02-20 inside this test (Nii at 11:00,
-- Zainab's test booking at 12:00). This is the result grid pgAdmin shows.
SELECT b.booking_id, m.full_name, r.name AS resource, b.hour_start
FROM booking b
JOIN member   m USING (member_id)
JOIN resource r USING (resource_id)
WHERE r.name = 'Room A'
  AND b.hour_start::date = DATE '2025-02-20'
ORDER BY b.hour_start;

ROLLBACK;   -- undo the test booking from Test 4


-- ---------------------------------------------------------------------
-- For the live review: run ONE of these on its own to see the raw error.
-- Each one fails, so nothing is saved.
-- ---------------------------------------------------------------------

-- Same room, same hour -> ERROR: duplicate key value violates unique
-- constraint "booking_one_per_resource_hour"
-- INSERT INTO booking (member_id, resource_id, hour_start)
-- VALUES (8, 1, '2025-02-20 11:00');

-- Half-hour start -> ERROR: new row for relation "booking" violates check
-- constraint "booking_whole_hour"
-- INSERT INTO booking (member_id, resource_id, hour_start)
-- VALUES (8, 1, '2025-02-20 11:30');

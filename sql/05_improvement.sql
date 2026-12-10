-- =====================================================================
-- The Hub Coworking: one improvement beyond the brief.
-- A ready-made monthly report of how much each meeting room is used.
-- Run after 01_schema.sql and 02_seed.sql.
--
-- Why: Q1 in 04_queries.sql answers "how well is each room used?" for
-- February only. To see any other month, someone has to edit four dates
-- in a 30-line query, and one typo gives a wrong answer. The manager needs
-- this number every month to decide whether rooms are worth keeping,
-- pricing, or converting to desks.
--
-- What: a VIEW is a saved query with a name. It stores no data, so it is
-- always up to date with the bookings table. It works out every month
-- by itself, so nobody edits dates again.
--
-- Why a view and not an index: the bookings are already indexed on
-- (resource_id, hour_start) by the "no double booking" UNIQUE constraint,
-- and that is exactly what the view searches by. A second index would
-- add nothing.
-- =====================================================================


-- ---------------------------------------------------------------------
-- The view: one row per room per month.
-- Months run from the first month with a booking to the last one.
-- Rooms with no bookings in a month still appear, with 0.
-- "Open hours" = weekdays, 09:00 to 17:00 (MODEL.md ambiguity log #12).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW room_utilisation AS
WITH months AS (
    -- every month from the first booking to the last, e.g. 2025-01-01, 2025-02-01
    SELECT generate_series(date_trunc('month', min(hour_start)),
                           date_trunc('month', max(hour_start)),
                           INTERVAL '1 month')::date AS month
    FROM booking
),
open_hours AS (
    -- one row per month: how many hours the rooms were open
    SELECT m.month, count(*) AS open_hours
    FROM months m
    CROSS JOIN LATERAL generate_series(m.month::timestamp,
                                       m.month + INTERVAL '1 month' - INTERVAL '1 hour',
                                       INTERVAL '1 hour') AS h(hour_start)
    WHERE extract(isodow FROM h.hour_start) BETWEEN 1 AND 5   -- Monday to Friday
      AND h.hour_start::time >= TIME '09:00'
      AND h.hour_start::time <  TIME '17:00'                  -- last start is 16:00
    GROUP BY m.month
),
booked AS (
    -- one row per room per month: hours booked (0 if none)
    SELECT r.resource_id, m.month, count(b.booking_id) AS booked_hours
    FROM resource r
    CROSS JOIN months m                                       -- every room x every month
    LEFT JOIN booking b
           ON b.resource_id = r.resource_id
          AND b.hour_start >= m.month                          -- month filter is in ON,
          AND b.hour_start <  m.month + INTERVAL '1 month'     -- so empty months survive
    WHERE r.resource_type = 'ROOM'                             -- rooms only, not desks
    GROUP BY r.resource_id, m.month
)
SELECT bk.resource_id,
       r.name                                                  AS room,
       bk.month,
       bk.booked_hours,
       oh.open_hours,
       round(100.0 * bk.booked_hours / oh.open_hours, 1)       AS utilisation_pct
FROM booked bk
JOIN resource r    ON r.resource_id = bk.resource_id
JOIN open_hours oh ON oh.month      = bk.month;

COMMENT ON VIEW room_utilisation IS
    'Meeting room use per month: hours booked vs open hours (weekdays 09:00-17:00).';


-- =====================================================================
-- BEFORE and AFTER: the same February answer.
-- =====================================================================

-- BEFORE: Q1 from 04_queries.sql, with February typed in by hand.
WITH available AS (
    SELECT count(*) AS available_hours
    FROM generate_series(TIMESTAMP '2025-02-01 00:00',
                         TIMESTAMP '2025-02-28 23:00',
                         INTERVAL '1 hour') AS h(hour_start)
    WHERE extract(isodow FROM h.hour_start) BETWEEN 1 AND 5
      AND h.hour_start::time >= TIME '09:00'
      AND h.hour_start::time <  TIME '17:00'
),
booked AS (
    SELECT r.resource_id,
           count(b.booking_id) AS booked_hours
    FROM resource r
    LEFT JOIN booking b
           ON b.resource_id = r.resource_id
          AND b.hour_start >= TIMESTAMP '2025-02-01'
          AND b.hour_start <  TIMESTAMP '2025-03-01'
    WHERE r.resource_type = 'ROOM'
    GROUP BY r.resource_id
)
SELECT r.name                                                  AS room,
       bk.booked_hours,
       a.available_hours,
       round(100.0 * bk.booked_hours / a.available_hours, 1)   AS utilisation_pct
FROM booked bk
JOIN resource r ON r.resource_id = bk.resource_id
CROSS JOIN available a
ORDER BY utilisation_pct DESC, room;

-- AFTER: one line. Change the date to see any other month.
SELECT room, booked_hours, open_hours, utilisation_pct
FROM room_utilisation
WHERE month = DATE '2025-02-01'
ORDER BY utilisation_pct DESC, room;


-- =====================================================================
-- What the view makes easy that Q1 could not do.
-- =====================================================================

-- 1. Trend: each room, month by month, so the manager sees if use is rising or falling.
SELECT room, month, booked_hours, open_hours, utilisation_pct
FROM room_utilisation
ORDER BY room, month;

-- 2. Under-used rooms: below 10% in any month (candidates for a price cut,
--    a promotion, or turning into desks).
SELECT room, month, utilisation_pct
FROM room_utilisation
WHERE utilisation_pct < 10
ORDER BY month, utilisation_pct;


-- =====================================================================
-- Proof that BEFORE and AFTER agree: this should return 0 rows.
-- (Rows in one result but not the other, in both directions.)
-- =====================================================================
WITH before AS (
    SELECT r.name AS room,
           count(b.booking_id) AS booked_hours
    FROM resource r
    LEFT JOIN booking b
           ON b.resource_id = r.resource_id
          AND b.hour_start >= TIMESTAMP '2025-02-01'
          AND b.hour_start <  TIMESTAMP '2025-03-01'
    WHERE r.resource_type = 'ROOM'
    GROUP BY r.name
),
after AS (
    SELECT room, booked_hours
    FROM room_utilisation
    WHERE month = DATE '2025-02-01'
)
(SELECT * FROM before EXCEPT SELECT * FROM after)
UNION ALL
(SELECT * FROM after EXCEPT SELECT * FROM before);

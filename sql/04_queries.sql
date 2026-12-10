-- =====================================================================
-- The Hub Coworking: answers to the five business questions.
-- Run after 01_schema.sql and 02_seed.sql.
--
-- "Today" is 2025-02-28, so "last month" / "February" means
-- [2025-02-01, 2025-03-01). Date ranges are half-open, like the schema.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Q1. How well is each room used?
-- Room hours booked in February 2025 as a share of the hours it was
-- available (weekdays, 09:00 to 17:00). Rooms nobody booked show 0.
-- ---------------------------------------------------------------------
WITH available AS (
    -- every opening hour in February: weekdays only, 09:00 .. 16:00 starts
    SELECT count(*) AS available_hours
    FROM generate_series(TIMESTAMP '2025-02-01 00:00',
                         TIMESTAMP '2025-02-28 23:00',
                         INTERVAL '1 hour') AS h(hour_start)
    WHERE extract(isodow FROM h.hour_start) BETWEEN 1 AND 5
      AND h.hour_start::time >= TIME '09:00'
      AND h.hour_start::time <  TIME '17:00'
),
booked AS (
    -- one row per room: count its February bookings BEFORE joining anything else
    SELECT r.resource_id,
           count(b.booking_id) AS booked_hours   -- count(b.x) gives 0 for no match
    FROM resource r
    LEFT JOIN booking b
           ON b.resource_id = r.resource_id
          AND b.hour_start >= TIMESTAMP '2025-02-01'   -- February filter is in ON,
          AND b.hour_start <  TIMESTAMP '2025-03-01'   -- so unbooked rooms survive
    WHERE r.resource_type = 'ROOM'                     -- filters rooms, not bookings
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


-- ---------------------------------------------------------------------
-- Q2. How much revenue does each member bring?
-- Invoiced amount per member for January and February 2025, side by side.
-- ---------------------------------------------------------------------
SELECT m.member_id,
       coalesce(m.full_name, m.email)                                     AS member,
       coalesce(c.name, '(none)')                                         AS company,
       coalesce(sum(i.amount_ghs) FILTER (WHERE i.billing_month = DATE '2025-01-01'), 0) AS jan_ghs,
       coalesce(sum(i.amount_ghs) FILTER (WHERE i.billing_month = DATE '2025-02-01'), 0) AS feb_ghs,
       coalesce(sum(i.amount_ghs), 0)                                     AS total_ghs
FROM member m
LEFT JOIN company c ON c.company_id = m.company_id
LEFT JOIN invoice i
       ON i.member_id = m.member_id
      AND i.billing_month IN (DATE '2025-01-01', DATE '2025-02-01')   -- in ON: members with no invoice still listed
GROUP BY m.member_id, m.full_name, m.email, c.name
ORDER BY total_ghs DESC, member;


-- ---------------------------------------------------------------------
-- Q3. Which members are barely using what they pay for?
-- Members who booked fewer ROOM hours in February than their plan includes.
-- Plan = the one held at the end of February (no proration, MODEL.md #8).
-- Only rooms count against included_room_hours (MODEL.md #11).
-- ---------------------------------------------------------------------
WITH room_hours AS (
    -- aggregate bookings first: one row per member, so the plan join can't multiply them
    SELECT b.member_id, count(*) AS room_hours_booked
    FROM booking b
    JOIN resource r ON r.resource_id = b.resource_id
    WHERE r.resource_type = 'ROOM'
      AND b.hour_start >= TIMESTAMP '2025-02-01'
      AND b.hour_start <  TIMESTAMP '2025-03-01'
    GROUP BY b.member_id
)
SELECT coalesce(m.full_name, m.email)                        AS member,
       ms.plan_code,
       pp.included_room_hours,
       coalesce(rh.room_hours_booked, 0)                     AS room_hours_booked,
       pp.included_room_hours - coalesce(rh.room_hours_booked, 0) AS unused_hours
FROM member m
JOIN membership ms                                   -- plan held on 2025-02-28
  ON ms.member_id = m.member_id
 AND ms.valid_from <= DATE '2025-02-28'
 AND (ms.valid_to IS NULL OR ms.valid_to > DATE '2025-02-28')
JOIN plan_price pp                                   -- that plan's price on 2025-02-28
  ON pp.plan_code = ms.plan_code
 AND pp.valid_from <= DATE '2025-02-28'
 AND (pp.valid_to IS NULL OR pp.valid_to > DATE '2025-02-28')
LEFT JOIN room_hours rh ON rh.member_id = m.member_id  -- LEFT: members with 0 bookings stay
WHERE coalesce(rh.room_hours_booked, 0) < pp.included_room_hours
ORDER BY unused_hours DESC, member;


-- ---------------------------------------------------------------------
-- Q4. Reconstruct an invoice, for a dispute.
-- Zainab Musah's January invoice next to February's: the plan and price each
-- was charged at (from the invoice's own plan_price_id), the plan period she
-- was on, and who changed it, so the 900 vs 300 difference is explained.
-- ---------------------------------------------------------------------
SELECT i.invoice_no,
       to_char(i.billing_month, 'YYYY-MM')        AS month,
       pp.plan_code                               AS plan_charged,
       pp.monthly_fee_ghs,
       i.extra_room_hours,
       pp.extra_room_hour_ghs,
       i.amount_ghs,
       i.amount_ghs - lag(i.amount_ghs) OVER (ORDER BY i.billing_month) AS change_vs_prev_ghs,
       ms.valid_from                              AS plan_from,
       ms.valid_to                                AS plan_to,
       coalesce(s.name, 'imported record')        AS plan_set_by,
       i.status
FROM member m
JOIN invoice i     ON i.member_id = m.member_id
JOIN plan_price pp ON pp.plan_price_id = i.plan_price_id     -- the price actually charged
JOIN membership ms                                           -- the plan period behind it
  ON ms.member_id = m.member_id
 AND ms.plan_code = pp.plan_code
 AND ms.valid_from < (i.billing_month + INTERVAL '1 month')::date
 AND (ms.valid_to IS NULL OR ms.valid_to > i.billing_month)
LEFT JOIN staff s  ON s.staff_id = ms.changed_by
WHERE m.full_name = 'Zainab Musah'
  AND i.billing_month IN (DATE '2025-01-01', DATE '2025-02-01')
ORDER BY i.billing_month;


-- ---------------------------------------------------------------------
-- Q5. Which plan was a member on, on a given date?
-- Example: Bright Asare on 2025-01-10. Change the two values in "params".
-- ---------------------------------------------------------------------
WITH params AS (
    SELECT 'Bright Asare'::text AS member_name, DATE '2025-01-10' AS on_date
)
SELECT coalesce(m.full_name, m.email)  AS member,
       p.on_date,
       ms.plan_code,
       pl.name                         AS plan_name,
       pp.monthly_fee_ghs,
       pp.included_room_hours,
       ms.valid_from,
       ms.valid_to
FROM params p
JOIN member m      ON m.full_name = p.member_name
JOIN membership ms                     -- half-open: from <= date < to
  ON ms.member_id = m.member_id
 AND ms.valid_from <= p.on_date
 AND (ms.valid_to IS NULL OR ms.valid_to > p.on_date)
JOIN plan pl       ON pl.plan_code = ms.plan_code
LEFT JOIN plan_price pp                -- LEFT: a plan with no price yet (VIRTUAL) still shows
  ON pp.plan_code = ms.plan_code
 AND pp.valid_from <= p.on_date
 AND (pp.valid_to IS NULL OR pp.valid_to > p.on_date);

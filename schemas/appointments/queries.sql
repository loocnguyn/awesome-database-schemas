-- Staff daily calendar screen for Maya Patel on 2026-06-15.
SELECT
  b.booking_code,
  b.starts_at,
  b.ends_at,
  b.status,
  s.name AS service_name,
  c.full_name AS customer_name
FROM bookings b
JOIN staff_members sm ON sm.id = b.staff_member_id
JOIN services s ON s.id = b.service_id
JOIN customers c ON c.id = b.customer_id
WHERE sm.email = 'maya.patel@example.com'
  AND b.starts_at >= '2026-06-15 00:00:00+00'
  AND b.starts_at < '2026-06-16 00:00:00+00'
  AND b.status <> 'cancelled'
ORDER BY b.starts_at;

-- Booking widget lookup: active Downtown staff who offer Classic Haircut on Mondays.
SELECT
  sm.full_name,
  wh.start_time,
  wh.end_time
FROM staff_members sm
JOIN locations l ON l.id = sm.location_id
JOIN staff_services ss ON ss.staff_member_id = sm.id
JOIN services s ON s.id = ss.service_id
JOIN working_hours wh ON wh.staff_member_id = sm.id
WHERE l.slug = 'downtown'
  AND s.slug = 'haircut-classic'
  AND sm.is_active
  AND wh.day_of_week = 1
ORDER BY sm.full_name, wh.start_time;

-- Customer appointment history screen for Ava Brooks.
SELECT
  b.booking_code,
  b.starts_at,
  b.status,
  l.name AS location_name,
  sm.full_name AS staff_name,
  s.name AS service_name,
  b.price_cents,
  b.currency
FROM bookings b
JOIN customers c ON c.id = b.customer_id
JOIN locations l ON l.id = b.location_id
JOIN staff_members sm ON sm.id = b.staff_member_id
JOIN services s ON s.id = b.service_id
WHERE c.email = 'ava.brooks@example.com'
ORDER BY b.starts_at DESC;

-- Manager weekly roster job: staff time off overlapping the week of 2026-06-15.
SELECT
  sm.full_name,
  l.name AS location_name,
  t.starts_at,
  t.ends_at,
  t.reason
FROM time_off_blocks t
JOIN staff_members sm ON sm.id = t.staff_member_id
JOIN locations l ON l.id = sm.location_id
WHERE tstzrange(t.starts_at, t.ends_at, '[)')
  && tstzrange('2026-06-15 00:00:00+00', '2026-06-22 00:00:00+00', '[)')
ORDER BY t.starts_at;

-- Finance dashboard: captured revenue by service.
SELECT
  s.slug,
  s.name,
  bp.currency,
  COUNT(bp.id) AS captured_count,
  SUM(bp.amount_cents) AS captured_total_cents
FROM booking_payments bp
JOIN bookings b ON b.id = bp.booking_id
JOIN services s ON s.id = b.service_id
WHERE bp.status = 'captured'
GROUP BY s.slug, s.name, bp.currency
ORDER BY captured_total_cents DESC;

-- Front desk check-in queue: confirmed Downtown bookings on 2026-06-15 without a captured payment.
SELECT
  b.booking_code,
  b.starts_at,
  c.full_name AS customer_name,
  sm.full_name AS staff_name,
  b.price_cents,
  b.currency
FROM bookings b
JOIN locations l ON l.id = b.location_id
JOIN customers c ON c.id = b.customer_id
JOIN staff_members sm ON sm.id = b.staff_member_id
WHERE l.slug = 'downtown'
  AND b.status = 'confirmed'
  AND b.starts_at >= '2026-06-15 00:00:00+00'
  AND b.starts_at < '2026-06-16 00:00:00+00'
  AND NOT EXISTS (
    SELECT 1
    FROM booking_payments bp
    WHERE bp.booking_id = b.id
      AND bp.status = 'captured'
  )
ORDER BY b.starts_at;

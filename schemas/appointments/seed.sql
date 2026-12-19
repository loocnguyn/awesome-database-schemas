INSERT INTO locations (slug, name, timezone, address, created_at) VALUES
  ('downtown', 'Downtown Studio', 'America/New_York', '120 Market St, Suite 200', '2026-01-10 09:00:00+00'),
  ('westside', 'Westside Wellness', 'America/Chicago', '480 Cedar Ave', '2026-01-12 09:00:00+00'),
  ('northgate', 'Northgate Clinic', 'America/Los_Angeles', '95 Pine Blvd', '2026-01-15 09:00:00+00');

INSERT INTO staff_members (location_id, email, full_name, role, created_at)
SELECT l.id, v.email, v.full_name, v.role, v.created_at
FROM (VALUES
  ('downtown', 'maya.patel@example.com', 'Maya Patel', 'stylist', '2026-01-20 10:00:00+00'::timestamptz),
  ('downtown', 'liam.chen@example.com', 'Liam Chen', 'stylist', '2026-01-21 10:00:00+00'::timestamptz),
  ('westside', 'sofia.rossi@example.com', 'Sofia Rossi', 'therapist', '2026-01-22 10:00:00+00'::timestamptz),
  ('northgate', 'noah.kim@example.com', 'Noah Kim', 'consultant', '2026-01-23 10:00:00+00'::timestamptz),
  ('northgate', 'clara.alvarez@example.com', 'Clara Alvarez', 'therapist', '2026-01-24 10:00:00+00'::timestamptz)
) AS v(location_slug, email, full_name, role, created_at)
JOIN locations l ON l.slug = v.location_slug;

INSERT INTO customers (email, full_name, phone, created_at) VALUES
  ('ava.brooks@example.com', 'Ava Brooks', '+1-555-0101', '2026-02-01 12:00:00+00'),
  ('ethan.wright@example.com', 'Ethan Wright', '+1-555-0102', '2026-02-05 14:30:00+00'),
  ('zoe.muller@example.com', 'Zoe Muller', '+1-555-0103', '2026-02-10 09:15:00+00'),
  ('omar.farooq@example.com', 'Omar Farooq', '+1-555-0104', '2026-02-14 16:45:00+00'),
  ('hana.sato@example.com', 'Hana Sato', '+1-555-0105', '2026-03-02 11:20:00+00'),
  ('lucas.silva@example.com', 'Lucas Silva', NULL, '2026-03-11 17:00:00+00');

INSERT INTO services (slug, name, duration_minutes, buffer_minutes, price_cents, currency, created_at) VALUES
  ('haircut-classic', 'Classic Haircut', 45, 10, 5500, 'USD', '2026-01-15 09:00:00+00'),
  ('hair-color-full', 'Full Hair Color', 90, 15, 14000, 'USD', '2026-01-15 09:05:00+00'),
  ('deep-tissue-60', 'Deep Tissue Massage', 60, 15, 9500, 'USD', '2026-01-15 09:10:00+00'),
  ('scalp-treatment', 'Scalp Treatment', 45, 5, 6500, 'USD', '2026-01-15 09:15:00+00'),
  ('style-consult', 'Style Consultation', 30, 5, 3000, 'USD', '2026-01-15 09:20:00+00');

INSERT INTO staff_services (staff_member_id, service_id, created_at)
SELECT sm.id, s.id, '2026-02-01 09:00:00+00'::timestamptz
FROM (VALUES
  ('maya.patel@example.com', 'haircut-classic'),
  ('maya.patel@example.com', 'hair-color-full'),
  ('maya.patel@example.com', 'style-consult'),
  ('liam.chen@example.com', 'haircut-classic'),
  ('liam.chen@example.com', 'scalp-treatment'),
  ('sofia.rossi@example.com', 'deep-tissue-60'),
  ('sofia.rossi@example.com', 'scalp-treatment'),
  ('noah.kim@example.com', 'haircut-classic'),
  ('noah.kim@example.com', 'style-consult'),
  ('clara.alvarez@example.com', 'deep-tissue-60')
) AS v(staff_email, service_slug)
JOIN staff_members sm ON sm.email = v.staff_email
JOIN services s ON s.slug = v.service_slug;

INSERT INTO working_hours (staff_member_id, day_of_week, start_time, end_time)
SELECT sm.id, v.day_of_week, v.start_time, v.end_time
FROM (VALUES
  ('maya.patel@example.com', 1, '09:00'::time, '13:00'::time),
  ('maya.patel@example.com', 1, '14:00'::time, '18:00'::time),
  ('maya.patel@example.com', 2, '09:00'::time, '17:00'::time),
  ('maya.patel@example.com', 3, '09:00'::time, '17:00'::time),
  ('liam.chen@example.com', 1, '09:00'::time, '17:00'::time),
  ('liam.chen@example.com', 2, '10:00'::time, '18:00'::time),
  ('sofia.rossi@example.com', 1, '10:00'::time, '18:00'::time),
  ('sofia.rossi@example.com', 3, '10:00'::time, '18:00'::time),
  ('noah.kim@example.com', 2, '12:00'::time, '19:00'::time),
  ('noah.kim@example.com', 4, '12:00'::time, '19:00'::time),
  ('clara.alvarez@example.com', 2, '11:00'::time, '18:00'::time),
  ('clara.alvarez@example.com', 5, '09:00'::time, '16:00'::time)
) AS v(staff_email, day_of_week, start_time, end_time)
JOIN staff_members sm ON sm.email = v.staff_email;

INSERT INTO time_off_blocks (staff_member_id, starts_at, ends_at, reason, notes, created_at)
SELECT sm.id, v.starts_at, v.ends_at, v.reason, v.notes, v.created_at
FROM (VALUES
  ('maya.patel@example.com', '2026-06-18 09:00:00+00'::timestamptz, '2026-06-18 18:00:00+00'::timestamptz, 'vacation', 'Family trip', '2026-05-20 10:00:00+00'::timestamptz),
  ('liam.chen@example.com', '2026-06-17 13:00:00+00'::timestamptz, '2026-06-17 17:00:00+00'::timestamptz, 'training', 'Color workshop', '2026-05-25 11:00:00+00'::timestamptz),
  ('sofia.rossi@example.com', '2026-06-19 10:00:00+00'::timestamptz, '2026-06-19 18:00:00+00'::timestamptz, 'personal', 'Dentist appointment', '2026-06-01 09:00:00+00'::timestamptz),
  ('noah.kim@example.com', '2026-06-16 09:00:00+00'::timestamptz, '2026-06-16 12:00:00+00'::timestamptz, 'sick', 'Morning rest', '2026-06-15 19:00:00+00'::timestamptz)
) AS v(staff_email, starts_at, ends_at, reason, notes, created_at)
JOIN staff_members sm ON sm.email = v.staff_email;

INSERT INTO bookings (
  booking_code,
  location_id,
  staff_member_id,
  customer_id,
  service_id,
  starts_at,
  ends_at,
  status,
  price_cents,
  currency,
  cancelled_at,
  created_at
)
SELECT
  v.booking_code,
  sm.location_id,
  sm.id,
  c.id,
  s.id,
  v.starts_at,
  v.ends_at,
  v.status,
  s.price_cents,
  s.currency,
  v.cancelled_at,
  v.created_at
FROM (VALUES
  ('BK-100001', 'maya.patel@example.com', 'ava.brooks@example.com', 'haircut-classic', '2026-06-15 09:00:00+00'::timestamptz, '2026-06-15 09:45:00+00'::timestamptz, 'completed', NULL::timestamptz, '2026-06-10 10:00:00+00'::timestamptz),
  ('BK-100002', 'maya.patel@example.com', 'ethan.wright@example.com', 'hair-color-full', '2026-06-15 10:00:00+00'::timestamptz, '2026-06-15 11:30:00+00'::timestamptz, 'confirmed', NULL::timestamptz, '2026-06-11 11:00:00+00'::timestamptz),
  ('BK-100003', 'maya.patel@example.com', 'zoe.muller@example.com', 'style-consult', '2026-06-15 10:30:00+00'::timestamptz, '2026-06-15 11:00:00+00'::timestamptz, 'cancelled', '2026-06-14 16:20:00+00'::timestamptz, '2026-06-12 09:00:00+00'::timestamptz),
  ('BK-100004', 'liam.chen@example.com', 'omar.farooq@example.com', 'haircut-classic', '2026-06-15 09:30:00+00'::timestamptz, '2026-06-15 10:15:00+00'::timestamptz, 'confirmed', NULL::timestamptz, '2026-06-12 15:00:00+00'::timestamptz),
  ('BK-100005', 'sofia.rossi@example.com', 'hana.sato@example.com', 'deep-tissue-60', '2026-06-15 11:00:00+00'::timestamptz, '2026-06-15 12:00:00+00'::timestamptz, 'confirmed', NULL::timestamptz, '2026-06-13 08:30:00+00'::timestamptz),
  ('BK-100006', 'sofia.rossi@example.com', 'lucas.silva@example.com', 'scalp-treatment', '2026-06-15 12:00:00+00'::timestamptz, '2026-06-15 12:45:00+00'::timestamptz, 'pending', NULL::timestamptz, '2026-06-13 13:45:00+00'::timestamptz),
  ('BK-100007', 'noah.kim@example.com', 'ava.brooks@example.com', 'style-consult', '2026-06-16 14:00:00+00'::timestamptz, '2026-06-16 14:30:00+00'::timestamptz, 'confirmed', NULL::timestamptz, '2026-06-14 10:00:00+00'::timestamptz),
  ('BK-100008', 'clara.alvarez@example.com', 'zoe.muller@example.com', 'deep-tissue-60', '2026-06-16 15:00:00+00'::timestamptz, '2026-06-16 16:00:00+00'::timestamptz, 'no_show', NULL::timestamptz, '2026-06-14 11:00:00+00'::timestamptz)
) AS v(booking_code, staff_email, customer_email, service_slug, starts_at, ends_at, status, cancelled_at, created_at)
JOIN staff_members sm ON sm.email = v.staff_email
JOIN customers c ON c.email = v.customer_email
JOIN services s ON s.slug = v.service_slug;

INSERT INTO booking_payments (booking_id, amount_cents, currency, method, status, paid_at, created_at)
SELECT b.id, v.amount_cents, b.currency, v.method, v.status, v.paid_at, v.created_at
FROM (VALUES
  ('BK-100001', 5500, 'card', 'captured', '2026-06-15 09:46:00+00'::timestamptz, '2026-06-15 09:45:30+00'::timestamptz),
  ('BK-100002', 14000, 'card', 'failed', NULL::timestamptz, '2026-06-14 18:05:00+00'::timestamptz),
  ('BK-100002', 14000, 'card', 'captured', '2026-06-14 18:10:00+00'::timestamptz, '2026-06-14 18:09:30+00'::timestamptz),
  ('BK-100003', 3000, 'card', 'refunded', '2026-06-12 09:05:00+00'::timestamptz, '2026-06-12 09:04:00+00'::timestamptz),
  ('BK-100004', 5500, 'cash', 'pending', NULL::timestamptz, '2026-06-12 15:01:00+00'::timestamptz),
  ('BK-100005', 9500, 'card', 'captured', '2026-06-14 20:15:00+00'::timestamptz, '2026-06-14 20:14:00+00'::timestamptz),
  ('BK-100007', 3000, 'transfer', 'captured', '2026-06-15 08:30:00+00'::timestamptz, '2026-06-15 08:29:00+00'::timestamptz)
) AS v(booking_code, amount_cents, method, status, paid_at, created_at)
JOIN bookings b ON b.booking_code = v.booking_code;

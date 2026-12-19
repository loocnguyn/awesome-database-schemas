INSERT INTO properties (code, name, timezone, check_in_time, check_out_time, created_at) VALUES
  ('HARBOR', 'Harbor View Hotel', 'America/New_York', '15:00', '11:00', '2026-01-05 09:00:00+00'),
  ('ALPINE', 'Alpine Lodge', 'America/Denver', '16:00', '10:00', '2026-01-06 09:00:00+00'),
  ('METRO', 'Metro Central Suites', 'America/Chicago', '15:00', '12:00', '2026-01-07 09:00:00+00');

INSERT INTO room_types (property_id, code, name, max_guests, base_rate_cents, currency)
SELECT p.id, v.code, v.name, v.max_guests, v.base_rate_cents, v.currency
FROM (VALUES
  ('HARBOR', 'STD-Q', 'Standard Queen', 2, 18000, 'USD'),
  ('HARBOR', 'DLX-K', 'Deluxe King', 2, 26000, 'USD'),
  ('ALPINE', 'CABIN-Q', 'Alpine Cabin Queen', 2, 22000, 'USD'),
  ('ALPINE', 'SUITE-F', 'Family Loft Suite', 4, 34000, 'USD'),
  ('METRO', 'STD-K', 'Metro King', 2, 20000, 'USD'),
  ('METRO', 'EXEC-S', 'Executive Suite', 3, 31000, 'USD')
) AS v(property_code, code, name, max_guests, base_rate_cents, currency)
JOIN properties p ON p.code = v.property_code;

INSERT INTO rooms (property_id, room_type_id, room_number, floor, housekeeping_status)
SELECT p.id, rt.id, v.room_number, v.floor, v.housekeeping_status
FROM (VALUES
  ('HARBOR', 'STD-Q', '101', 1, 'clean'),
  ('HARBOR', 'STD-Q', '102', 1, 'clean'),
  ('HARBOR', 'DLX-K', '201', 2, 'clean'),
  ('HARBOR', 'DLX-K', '202', 2, 'clean'),
  ('ALPINE', 'CABIN-Q', '101', 1, 'clean'),
  ('ALPINE', 'SUITE-F', '201', 2, 'inspecting'),
  ('METRO', 'STD-K', '301', 3, 'clean'),
  ('METRO', 'EXEC-S', '302', 3, 'out_of_order')
) AS v(property_code, room_type_code, room_number, floor, housekeeping_status)
JOIN properties p ON p.code = v.property_code
JOIN room_types rt ON rt.property_id = p.id AND rt.code = v.room_type_code;

INSERT INTO nightly_rates (room_type_id, stay_date, rate_cents, currency)
SELECT rt.id, v.stay_date, v.rate_cents, rt.currency
FROM (VALUES
  ('HARBOR', 'STD-Q', '2026-07-10'::date, 19000),
  ('HARBOR', 'STD-Q', '2026-07-11'::date, 21000),
  ('HARBOR', 'STD-Q', '2026-07-12'::date, 19000),
  ('HARBOR', 'STD-Q', '2026-07-13'::date, 18000),
  ('HARBOR', 'DLX-K', '2026-07-10'::date, 27000),
  ('HARBOR', 'DLX-K', '2026-07-11'::date, 27000),
  ('HARBOR', 'DLX-K', '2026-07-12'::date, 28000),
  ('ALPINE', 'CABIN-Q', '2026-07-10'::date, 22000),
  ('ALPINE', 'CABIN-Q', '2026-07-11'::date, 22000),
  ('METRO', 'STD-K', '2026-07-11'::date, 20000)
) AS v(property_code, room_type_code, stay_date, rate_cents)
JOIN properties p ON p.code = v.property_code
JOIN room_types rt ON rt.property_id = p.id AND rt.code = v.room_type_code;

INSERT INTO guests (email, full_name, phone, document_number, created_at) VALUES
  ('nora.lind@example.com', 'Nora Lind', '+1-555-0201', 'P1049281', '2026-05-01 10:00:00+00'),
  ('david.okafor@example.com', 'David Okafor', '+1-555-0202', 'P2084112', '2026-05-04 11:30:00+00'),
  ('priya.nair@example.com', 'Priya Nair', '+1-555-0203', 'P3091455', '2026-05-10 15:20:00+00'),
  ('marco.conti@example.com', 'Marco Conti', '+1-555-0204', 'P4018273', '2026-05-15 09:40:00+00'),
  ('elena.kovacs@example.com', 'Elena Kovacs', '+1-555-0205', 'P5029384', '2026-05-19 16:00:00+00'),
  ('sam.park@example.com', 'Sam Park', '+1-555-0206', 'P6031942', '2026-06-01 08:45:00+00'),
  ('claire.dubois@example.com', 'Claire Dubois', '+1-555-0207', 'P7045120', '2026-06-05 13:10:00+00');

INSERT INTO reservations (
  confirmation_code,
  room_id,
  guest_id,
  check_in_date,
  check_out_date,
  guest_count,
  status,
  quoted_total_cents,
  currency,
  cancelled_at,
  created_at
)
SELECT
  v.confirmation_code,
  r.id,
  g.id,
  v.check_in_date,
  v.check_out_date,
  v.guest_count,
  v.status,
  v.quoted_total_cents,
  'USD',
  v.cancelled_at,
  v.created_at
FROM (VALUES
  ('RES-200001', 'HARBOR', '101', 'nora.lind@example.com', '2026-07-08'::date, '2026-07-10'::date, 2, 'checked_out', 36000, NULL::timestamptz, '2026-06-15 10:00:00+00'::timestamptz),
  ('RES-200002', 'HARBOR', '101', 'david.okafor@example.com', '2026-07-10'::date, '2026-07-13'::date, 2, 'checked_in', 57000, NULL::timestamptz, '2026-06-18 14:20:00+00'::timestamptz),
  ('RES-200003', 'HARBOR', '201', 'priya.nair@example.com', '2026-07-10'::date, '2026-07-12'::date, 2, 'checked_in', 54000, NULL::timestamptz, '2026-06-20 09:15:00+00'::timestamptz),
  ('RES-200004', 'HARBOR', '102', 'marco.conti@example.com', '2026-07-11'::date, '2026-07-14'::date, 1, 'confirmed', 54000, NULL::timestamptz, '2026-06-22 17:00:00+00'::timestamptz),
  ('RES-200005', 'HARBOR', '102', 'elena.kovacs@example.com', '2026-07-11'::date, '2026-07-13'::date, 2, 'cancelled', 36000, '2026-07-05 14:00:00+00'::timestamptz, '2026-06-25 12:30:00+00'::timestamptz),
  ('RES-200006', 'ALPINE', '101', 'sam.park@example.com', '2026-07-10'::date, '2026-07-12'::date, 2, 'checked_in', 44000, NULL::timestamptz, '2026-06-28 11:00:00+00'::timestamptz),
  ('RES-200007', 'METRO', '301', 'claire.dubois@example.com', '2026-07-11'::date, '2026-07-13'::date, 1, 'confirmed', 40000, NULL::timestamptz, '2026-07-01 16:45:00+00'::timestamptz)
) AS v(confirmation_code, property_code, room_number, guest_email, check_in_date, check_out_date, guest_count, status, quoted_total_cents, cancelled_at, created_at)
JOIN properties p ON p.code = v.property_code
JOIN rooms r ON r.property_id = p.id AND r.room_number = v.room_number
JOIN guests g ON g.email = v.guest_email;

INSERT INTO stays (reservation_id, room_id, checked_in_at, checked_out_at, keycard_count)
SELECT res.id, res.room_id, v.checked_in_at, v.checked_out_at, v.keycard_count
FROM (VALUES
  ('RES-200001', '2026-07-08 15:20:00+00'::timestamptz, '2026-07-10 10:15:00+00'::timestamptz, 2),
  ('RES-200002', '2026-07-10 15:40:00+00'::timestamptz, NULL::timestamptz, 2),
  ('RES-200003', '2026-07-10 16:10:00+00'::timestamptz, NULL::timestamptz, 2),
  ('RES-200006', '2026-07-10 17:00:00+00'::timestamptz, NULL::timestamptz, 2)
) AS v(confirmation_code, checked_in_at, checked_out_at, keycard_count)
JOIN reservations res ON res.confirmation_code = v.confirmation_code;

INSERT INTO stay_guests (stay_id, guest_id, is_primary)
SELECT s.id, g.id, v.is_primary
FROM (VALUES
  ('RES-200001', 'nora.lind@example.com', true),
  ('RES-200001', 'elena.kovacs@example.com', false),
  ('RES-200002', 'david.okafor@example.com', true),
  ('RES-200003', 'priya.nair@example.com', true),
  ('RES-200003', 'claire.dubois@example.com', false),
  ('RES-200006', 'sam.park@example.com', true)
) AS v(confirmation_code, guest_email, is_primary)
JOIN reservations res ON res.confirmation_code = v.confirmation_code
JOIN stays s ON s.reservation_id = res.id
JOIN guests g ON g.email = v.guest_email;

INSERT INTO invoices (
  invoice_number,
  reservation_id,
  status,
  subtotal_cents,
  tax_cents,
  total_cents,
  currency,
  issued_at,
  paid_at,
  created_at
)
SELECT
  v.invoice_number,
  res.id,
  v.status,
  v.subtotal_cents,
  v.tax_cents,
  v.subtotal_cents + v.tax_cents,
  res.currency,
  v.issued_at,
  v.paid_at,
  v.created_at
FROM (VALUES
  ('INV-2026-00001', 'RES-200001', 'void', 36000, 3600, '2026-07-10 10:00:00+00'::timestamptz, NULL::timestamptz, '2026-07-10 09:55:00+00'::timestamptz),
  ('INV-2026-00002', 'RES-200001', 'paid', 38500, 3850, '2026-07-10 10:10:00+00'::timestamptz, '2026-07-10 10:12:00+00'::timestamptz, '2026-07-10 10:08:00+00'::timestamptz),
  ('INV-2026-00003', 'RES-200002', 'draft', 57000, 5700, NULL::timestamptz, NULL::timestamptz, '2026-07-10 15:45:00+00'::timestamptz),
  ('INV-2026-00004', 'RES-200003', 'issued', 56000, 5600, '2026-07-11 08:00:00+00'::timestamptz, NULL::timestamptz, '2026-07-11 07:55:00+00'::timestamptz),
  ('INV-2026-00005', 'RES-200006', 'issued', 44000, 4400, '2026-07-11 09:00:00+00'::timestamptz, NULL::timestamptz, '2026-07-11 08:50:00+00'::timestamptz)
) AS v(invoice_number, confirmation_code, status, subtotal_cents, tax_cents, issued_at, paid_at, created_at)
JOIN reservations res ON res.confirmation_code = v.confirmation_code;

INSERT INTO invoice_items (
  invoice_id,
  item_type,
  description,
  charge_date,
  quantity,
  unit_price_cents,
  line_total_cents,
  currency
)
SELECT
  inv.id,
  v.item_type,
  v.description,
  v.charge_date,
  v.quantity,
  v.unit_price_cents,
  v.quantity * v.unit_price_cents,
  inv.currency
FROM (VALUES
  ('INV-2026-00002', 'room_night', 'Standard Queen night', '2026-07-08'::date, 1, 18000),
  ('INV-2026-00002', 'room_night', 'Standard Queen night', '2026-07-09'::date, 1, 18000),
  ('INV-2026-00002', 'minibar', 'Sparkling water and snacks', '2026-07-09'::date, 1, 2500),
  ('INV-2026-00003', 'room_night', 'Standard Queen 3-night stay', '2026-07-10'::date, 3, 19000),
  ('INV-2026-00004', 'room_night', 'Deluxe King night', '2026-07-10'::date, 1, 27000),
  ('INV-2026-00004', 'room_night', 'Deluxe King night', '2026-07-11'::date, 1, 27000),
  ('INV-2026-00004', 'parking', 'Overnight valet parking', '2026-07-10'::date, 2, 2000),
  ('INV-2026-00004', 'discount', 'Loyalty member credit', '2026-07-11'::date, 1, -2000),
  ('INV-2026-00005', 'room_night', 'Alpine Cabin Queen 2-night stay', '2026-07-10'::date, 2, 22000)
) AS v(invoice_number, item_type, description, charge_date, quantity, unit_price_cents)
JOIN invoices inv ON inv.invoice_number = v.invoice_number;

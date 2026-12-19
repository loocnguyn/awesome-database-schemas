-- A staff member cannot have two active bookings that overlap in time.
DO $$
BEGIN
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
    currency
  )
  SELECT
    'BK-900001',
    sm.location_id,
    sm.id,
    c.id,
    s.id,
    '2026-06-15 10:30:00+00',
    '2026-06-15 11:15:00+00',
    'confirmed',
    s.price_cents,
    s.currency
  FROM staff_members sm
  JOIN customers c ON c.email = 'ava.brooks@example.com'
  JOIN services s ON s.slug = 'haircut-classic'
  WHERE sm.email = 'maya.patel@example.com';
  RAISE EXCEPTION 'accepted bad data: overlapping staff booking';
EXCEPTION
  WHEN exclusion_violation THEN NULL;
END $$;

-- A staff member cannot have two overlapping time off blocks.
DO $$
BEGIN
  INSERT INTO time_off_blocks (staff_member_id, starts_at, ends_at, reason)
  SELECT
    sm.id,
    '2026-06-18 12:00:00+00',
    '2026-06-18 15:00:00+00',
    'personal'
  FROM staff_members sm
  WHERE sm.email = 'maya.patel@example.com';
  RAISE EXCEPTION 'accepted bad data: overlapping time off';
EXCEPTION
  WHEN exclusion_violation THEN NULL;
END $$;

-- A booking cannot assign a staff member to a service they do not offer.
DO $$
BEGIN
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
    currency
  )
  SELECT
    'BK-900002',
    sm.location_id,
    sm.id,
    c.id,
    s.id,
    '2026-06-15 15:00:00+00',
    '2026-06-15 16:00:00+00',
    'confirmed',
    s.price_cents,
    s.currency
  FROM staff_members sm
  JOIN customers c ON c.email = 'ava.brooks@example.com'
  JOIN services s ON s.slug = 'deep-tissue-60'
  WHERE sm.email = 'maya.patel@example.com';
  RAISE EXCEPTION 'accepted bad data: unqualified staff for service';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- A booking cannot have more than one captured payment.
DO $$
BEGIN
  INSERT INTO booking_payments (booking_id, amount_cents, currency, method, status, paid_at)
  SELECT
    b.id,
    b.price_cents,
    b.currency,
    'card',
    'captured',
    '2026-06-15 10:00:00+00'
  FROM bookings b
  WHERE b.booking_code = 'BK-100001';
  RAISE EXCEPTION 'accepted bad data: duplicate captured payment';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A cancelled booking must record a cancelled_at timestamp.
DO $$
BEGIN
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
    cancelled_at
  )
  SELECT
    'BK-900003',
    sm.location_id,
    sm.id,
    c.id,
    s.id,
    '2026-06-17 09:00:00+00',
    '2026-06-17 09:45:00+00',
    'cancelled',
    s.price_cents,
    s.currency,
    NULL
  FROM staff_members sm
  JOIN customers c ON c.email = 'ava.brooks@example.com'
  JOIN services s ON s.slug = 'haircut-classic'
  WHERE sm.email = 'maya.patel@example.com';
  RAISE EXCEPTION 'accepted bad data: cancelled booking without cancelled_at';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A booking cannot end before or at the time it starts.
DO $$
BEGIN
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
    currency
  )
  SELECT
    'BK-900004',
    sm.location_id,
    sm.id,
    c.id,
    s.id,
    '2026-06-17 11:00:00+00',
    '2026-06-17 10:30:00+00',
    'confirmed',
    s.price_cents,
    s.currency
  FROM staff_members sm
  JOIN customers c ON c.email = 'ava.brooks@example.com'
  JOIN services s ON s.slug = 'haircut-classic'
  WHERE sm.email = 'maya.patel@example.com';
  RAISE EXCEPTION 'accepted bad data: ends_at before starts_at';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

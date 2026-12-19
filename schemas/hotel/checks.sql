-- A room cannot be booked twice for overlapping nights.
DO $$
BEGIN
  INSERT INTO reservations (
    confirmation_code,
    room_id,
    guest_id,
    check_in_date,
    check_out_date,
    guest_count,
    status,
    quoted_total_cents,
    currency
  )
  SELECT
    'RES-900001',
    r.id,
    g.id,
    '2026-07-12',
    '2026-07-14',
    2,
    'confirmed',
    38000,
    'USD'
  FROM properties p
  JOIN rooms r ON r.property_id = p.id AND r.room_number = '101'
  JOIN guests g ON g.email = 'marco.conti@example.com'
  WHERE p.code = 'HARBOR';
  RAISE EXCEPTION 'accepted bad data: double booking';
EXCEPTION
  WHEN exclusion_violation THEN NULL;
END $$;

-- A physical room cannot have two active stays at the same time.
DO $$
BEGIN
  INSERT INTO stays (reservation_id, room_id, checked_in_at, checked_out_at, keycard_count)
  SELECT
    res.id,
    occupied_room.id,
    '2026-07-11 15:00:00+00',
    NULL,
    1
  FROM reservations res
  JOIN properties p ON p.code = 'HARBOR'
  JOIN rooms occupied_room ON occupied_room.property_id = p.id AND occupied_room.room_number = '101'
  WHERE res.confirmation_code = 'RES-200004';
  RAISE EXCEPTION 'accepted bad data: two active stays in one room';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A reservation cannot have two active non-void invoices.
DO $$
BEGIN
  INSERT INTO invoices (
    invoice_number,
    reservation_id,
    status,
    subtotal_cents,
    tax_cents,
    total_cents,
    currency,
    issued_at
  )
  SELECT
    'INV-2026-90001',
    res.id,
    'issued',
    57000,
    5700,
    62700,
    'USD',
    '2026-07-11 12:00:00+00'
  FROM reservations res
  WHERE res.confirmation_code = 'RES-200002';
  RAISE EXCEPTION 'accepted bad data: duplicate active invoice';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A room cannot reference a room type that belongs to a different property.
DO $$
BEGIN
  INSERT INTO rooms (property_id, room_type_id, room_number, floor, housekeeping_status)
  SELECT
    p_harbor.id,
    rt_alpine.id,
    '999',
    9,
    'clean'
  FROM properties p_harbor
  JOIN properties p_alpine ON p_alpine.code = 'ALPINE'
  JOIN room_types rt_alpine ON rt_alpine.property_id = p_alpine.id AND rt_alpine.code = 'CABIN-Q'
  WHERE p_harbor.code = 'HARBOR';
  RAISE EXCEPTION 'accepted bad data: cross-property room type';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- An invoice total must equal subtotal_cents plus tax_cents.
DO $$
BEGIN
  INSERT INTO invoices (
    invoice_number,
    reservation_id,
    status,
    subtotal_cents,
    tax_cents,
    total_cents,
    currency
  )
  SELECT
    'INV-2026-90002',
    res.id,
    'draft',
    54000,
    5400,
    50000,
    'USD'
  FROM reservations res
  WHERE res.confirmation_code = 'RES-200004';
  RAISE EXCEPTION 'accepted bad data: mismatched invoice total';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A discount invoice item must have a negative unit price.
DO $$
BEGIN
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
    'discount',
    'Invalid positive discount',
    '2026-07-11',
    1,
    1500,
    1500,
    inv.currency
  FROM invoices inv
  WHERE inv.invoice_number = 'INV-2026-00004';
  RAISE EXCEPTION 'accepted bad data: positive discount item';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

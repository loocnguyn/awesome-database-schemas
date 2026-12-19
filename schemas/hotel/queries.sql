-- Booking search screen: available rooms at Harbor View Hotel for 2026-07-11 to 2026-07-13.
SELECT
  r.room_number,
  rt.code AS room_type_code,
  rt.name AS room_type_name,
  rt.max_guests,
  rt.base_rate_cents,
  rt.currency
FROM rooms r
JOIN properties p ON p.id = r.property_id
JOIN room_types rt ON rt.id = r.room_type_id
WHERE p.code = 'HARBOR'
  AND r.housekeeping_status <> 'out_of_order'
  AND NOT EXISTS (
    SELECT 1
    FROM reservations res
    WHERE res.room_id = r.id
      AND res.status IN ('confirmed', 'checked_in')
      AND daterange(res.check_in_date, res.check_out_date, '[)')
        && daterange('2026-07-11', '2026-07-13', '[)')
  )
ORDER BY r.room_number;

-- Front desk arrivals report: confirmed reservations arriving on 2026-07-11.
SELECT
  p.code AS property_code,
  res.confirmation_code,
  r.room_number,
  r.housekeeping_status,
  g.full_name AS guest_name,
  res.check_in_date,
  res.check_out_date
FROM reservations res
JOIN rooms r ON r.id = res.room_id
JOIN properties p ON p.id = r.property_id
JOIN guests g ON g.id = res.guest_id
WHERE res.check_in_date = '2026-07-11'
  AND res.status = 'confirmed'
ORDER BY p.code, r.room_number;

-- In-house occupancy screen: rooms currently checked in with their primary guest.
SELECT
  p.code AS property_code,
  r.room_number,
  res.confirmation_code,
  g.full_name AS primary_guest,
  s.checked_in_at,
  res.check_out_date
FROM stays s
JOIN reservations res ON res.id = s.reservation_id
JOIN rooms r ON r.id = s.room_id
JOIN properties p ON p.id = r.property_id
JOIN stay_guests sg ON sg.stay_id = s.id AND sg.is_primary
JOIN guests g ON g.id = sg.guest_id
WHERE s.checked_out_at IS NULL
ORDER BY p.code, r.room_number;

-- Rate quote calculation: nightly rate for Harbor Standard Queen from 2026-07-10 through 2026-07-14.
SELECT
  d.stay_date,
  COALESCE(nr.rate_cents, rt.base_rate_cents) AS effective_rate_cents,
  rt.currency
FROM properties p
JOIN room_types rt ON rt.property_id = p.id AND rt.code = 'STD-Q'
CROSS JOIN generate_series('2026-07-10'::date, '2026-07-14'::date, interval '1 day') AS gs(dt)
CROSS JOIN LATERAL (SELECT gs.dt::date AS stay_date) d
LEFT JOIN nightly_rates nr
  ON nr.room_type_id = rt.id
  AND nr.stay_date = d.stay_date
WHERE p.code = 'HARBOR'
ORDER BY d.stay_date;

-- Accounts receivable job: issued invoices still awaiting payment.
SELECT
  inv.invoice_number,
  res.confirmation_code,
  g.full_name AS guest_name,
  g.email AS guest_email,
  inv.total_cents,
  inv.currency,
  inv.issued_at
FROM invoices inv
JOIN reservations res ON res.id = inv.reservation_id
JOIN guests g ON g.id = res.guest_id
WHERE inv.status = 'issued'
ORDER BY inv.issued_at;

-- Guest folio screen: line items for invoice INV-2026-00004.
SELECT
  inv.invoice_number,
  ii.charge_date,
  ii.item_type,
  ii.description,
  ii.quantity,
  ii.unit_price_cents,
  ii.line_total_cents,
  ii.currency
FROM invoice_items ii
JOIN invoices inv ON inv.id = ii.invoice_id
WHERE inv.invoice_number = 'INV-2026-00004'
ORDER BY ii.charge_date, ii.id;

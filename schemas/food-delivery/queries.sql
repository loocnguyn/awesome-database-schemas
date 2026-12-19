-- Home screen: active restaurants open on Friday at 18:00 (minute 1080) with ratings.
SELECT
  r.slug,
  r.name,
  r.cuisine,
  r.delivery_fee_cents,
  r.currency,
  lower(rh.open_minutes) AS opens_at_minute,
  upper(rh.open_minutes) AS closes_at_minute,
  rs.avg_rating,
  COALESCE(rs.rating_count, 0) AS rating_count
FROM restaurants r
JOIN restaurant_hours rh ON rh.restaurant_id = r.id
LEFT JOIN LATERAL (
  SELECT
    ROUND(AVG(rt.restaurant_rating), 2) AS avg_rating,
    COUNT(*) AS rating_count
  FROM ratings rt
  WHERE rt.restaurant_id = r.id
) rs ON true
WHERE r.is_active
  AND rh.day_of_week = 5
  AND rh.open_minutes @> 1080
ORDER BY rs.avg_rating DESC NULLS LAST, r.name;

-- Restaurant menu screen: available items and their customization options.
SELECT
  mi.category,
  mi.name AS item_name,
  mi.price_cents,
  mi.currency,
  mio.group_name,
  mio.option_name,
  mio.price_delta_cents
FROM restaurants r
JOIN menu_items mi ON mi.restaurant_id = r.id AND mi.is_available
LEFT JOIN menu_item_options mio ON mio.menu_item_id = mi.id AND mio.is_available
WHERE r.slug = 'noodle-house'
ORDER BY mi.category, mi.name, mio.group_name, mio.option_name;

-- Order receipt screen: itemized dishes with selected options and line totals.
SELECT
  o.order_number,
  oi.id AS line_id,
  oi.item_name_snapshot,
  oi.quantity,
  oi.unit_price_cents,
  COALESCE(opts.options_summary, '') AS selected_options,
  COALESCE(opts.options_cents, 0) AS options_cents_per_unit,
  oi.quantity * (oi.unit_price_cents + COALESCE(opts.options_cents, 0)) AS line_total_cents,
  oi.currency
FROM orders o
JOIN order_items oi ON oi.order_id = o.id
LEFT JOIN LATERAL (
  SELECT
    string_agg(oio.option_name_snapshot, ', ' ORDER BY oio.id) AS options_summary,
    SUM(oio.price_delta_cents) AS options_cents
  FROM order_item_options oio
  WHERE oio.order_item_id = oi.id
) opts ON true
WHERE o.order_number = 'FD-2026-0001'
ORDER BY oi.id;

-- Order tracking screen: full status timeline with minutes elapsed since placement.
SELECT
  o.order_number,
  e.status,
  e.changed_by,
  e.note,
  e.changed_at,
  ROUND(EXTRACT(EPOCH FROM (e.changed_at - o.placed_at)) / 60.0, 1) AS minutes_since_placed
FROM orders o
JOIN order_status_events e ON e.order_id = o.id
WHERE o.order_number = 'FD-2026-0001'
ORDER BY e.changed_at;

-- Dispatch board: active undelivered orders with assigned courier and latest event.
SELECT
  o.order_number,
  o.status,
  r.name AS restaurant_name,
  cu.full_name AS customer_name,
  co.full_name AS courier_name,
  co.vehicle_type,
  latest.note AS latest_note,
  latest.changed_at AS last_updated_at
FROM orders o
JOIN restaurants r ON r.id = o.restaurant_id
JOIN customers cu ON cu.id = o.customer_id
LEFT JOIN couriers co ON co.id = o.courier_id
LEFT JOIN LATERAL (
  SELECT e.note, e.changed_at
  FROM order_status_events e
  WHERE e.order_id = o.id
  ORDER BY e.changed_at DESC
  LIMIT 1
) latest ON true
WHERE o.status NOT IN ('delivered', 'cancelled')
ORDER BY o.placed_at ASC;

-- Courier performance report: completed deliveries and average courier rating.
SELECT
  co.full_name,
  co.vehicle_type,
  co.status,
  COUNT(o.id) FILTER (WHERE o.status = 'delivered') AS delivered_orders,
  ROUND(AVG(rt.courier_rating), 2) AS avg_courier_rating
FROM couriers co
LEFT JOIN orders o ON o.courier_id = co.id
LEFT JOIN ratings rt ON rt.order_id = o.id
GROUP BY co.id, co.full_name, co.vehicle_type, co.status
ORDER BY delivered_orders DESC, co.full_name;

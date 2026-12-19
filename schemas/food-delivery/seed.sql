INSERT INTO customers (email, full_name, phone, created_at) VALUES
  ('elena.rossi@example.com', 'Elena Rossi', '+1-206-555-0101', '2026-01-03T10:00:00Z'),
  ('omar.hassan@example.com', 'Omar Hassan', '+1-206-555-0102', '2026-01-04T11:30:00Z'),
  ('hannah.kim@example.com', 'Hannah Kim', '+1-206-555-0103', '2026-01-05T14:15:00Z'),
  ('lucas.silva@example.com', 'Lucas Silva', '+1-206-555-0104', '2026-01-06T09:45:00Z');

INSERT INTO restaurants (slug, name, cuisine, city, timezone, delivery_fee_cents, currency, is_active, created_at) VALUES
  ('noodle-house', 'Noodle House', 'Japanese', 'Seattle', 'America/Los_Angeles', 399, 'USD', true, '2026-01-01T08:00:00Z'),
  ('verde-taqueria', 'Verde Taqueria', 'Mexican', 'Seattle', 'America/Los_Angeles', 299, 'USD', true, '2026-01-01T08:10:00Z'),
  ('brick-oven-pizza', 'Brick Oven Pizza', 'Italian', 'Seattle', 'America/Los_Angeles', 450, 'USD', true, '2026-01-01T08:20:00Z');

INSERT INTO restaurant_hours (restaurant_id, day_of_week, open_minutes)
SELECT r.id, v.day_of_week, v.open_minutes
FROM (VALUES
  ('noodle-house', 1, int4range(690, 870, '[)')),
  ('noodle-house', 1, int4range(1020, 1320, '[)')),
  ('noodle-house', 5, int4range(690, 1380, '[)')),
  ('verde-taqueria', 1, int4range(660, 1260, '[)')),
  ('verde-taqueria', 5, int4range(660, 1350, '[)')),
  ('brick-oven-pizza', 5, int4range(960, 1380, '[)'))
) AS v(slug, day_of_week, open_minutes)
JOIN restaurants r ON r.slug = v.slug;

INSERT INTO menu_items (restaurant_id, name, category, price_cents, currency, is_available)
SELECT r.id, v.name, v.category, v.price_cents, r.currency, v.is_available
FROM (VALUES
  ('noodle-house', 'Tonkotsu Ramen', 'Mains', 1550, true),
  ('noodle-house', 'Pork Gyoza', 'Sides', 750, true),
  ('verde-taqueria', 'Carne Asada Burrito', 'Mains', 1350, true),
  ('verde-taqueria', 'Chips and Guacamole', 'Sides', 600, true),
  ('brick-oven-pizza', 'Margherita Pizza', 'Mains', 1600, true),
  ('brick-oven-pizza', 'Garlic Knots', 'Sides', 650, true)
) AS v(slug, name, category, price_cents, is_available)
JOIN restaurants r ON r.slug = v.slug;

INSERT INTO menu_item_options (menu_item_id, group_name, option_name, price_delta_cents, currency, is_available)
SELECT mi.id, v.group_name, v.option_name, v.price_delta_cents, mi.currency, true
FROM (VALUES
  ('noodle-house', 'Tonkotsu Ramen', 'Spice Level', 'Mild', 0),
  ('noodle-house', 'Tonkotsu Ramen', 'Spice Level', 'Spicy', 0),
  ('noodle-house', 'Tonkotsu Ramen', 'Extras', 'Soft Boiled Egg', 200),
  ('noodle-house', 'Tonkotsu Ramen', 'Extras', 'Extra Chashu', 350),
  ('verde-taqueria', 'Carne Asada Burrito', 'Extras', 'Guacamole', 250),
  ('verde-taqueria', 'Carne Asada Burrito', 'Size', 'Large', 300),
  ('brick-oven-pizza', 'Margherita Pizza', 'Crust', 'Gluten Free', 300)
) AS v(slug, item_name, group_name, option_name, price_delta_cents)
JOIN restaurants r ON r.slug = v.slug
JOIN menu_items mi ON mi.restaurant_id = r.id AND mi.name = v.item_name;

INSERT INTO couriers (email, full_name, vehicle_type, status, created_at) VALUES
  ('maya.lin@example.com', 'Maya Lin', 'bike', 'delivering', '2026-01-02T09:00:00Z'),
  ('diego.morales@example.com', 'Diego Morales', 'scooter', 'available', '2026-01-02T09:10:00Z'),
  ('samir.nair@example.com', 'Samir Nair', 'car', 'offline', '2026-01-02T09:20:00Z');

INSERT INTO orders (order_number, customer_id, restaurant_id, courier_id, delivery_address, status, currency, subtotal_cents, delivery_fee_cents, tip_cents, total_cents, placed_at, delivered_at)
SELECT v.order_number, c.id, r.id, co.id, v.delivery_address, v.status, r.currency, v.subtotal_cents, v.delivery_fee_cents, v.tip_cents, v.total_cents, v.placed_at, v.delivered_at
FROM (VALUES
  ('FD-2026-0001', 'elena.rossi@example.com', 'noodle-house', 'maya.lin@example.com', '1205 Pike St Apt 4C, Seattle', 'delivered', 4050, 399, 500, 4949, '2026-01-16T18:10:00Z'::timestamptz, '2026-01-16T18:48:00Z'::timestamptz),
  ('FD-2026-0002', 'omar.hassan@example.com', 'verde-taqueria', 'diego.morales@example.com', '410 Mercer St, Seattle', 'delivered', 2500, 299, 400, 3199, '2026-01-16T19:05:00Z'::timestamptz, '2026-01-16T19:39:00Z'::timestamptz),
  ('FD-2026-0003', 'hannah.kim@example.com', 'brick-oven-pizza', 'samir.nair@example.com', '880 Ballard Ave NW, Seattle', 'delivered', 1900, 450, 350, 2700, '2026-01-16T20:00:00Z'::timestamptz, '2026-01-16T20:42:00Z'::timestamptz),
  ('FD-2026-0004', 'lucas.silva@example.com', 'noodle-house', 'maya.lin@example.com', '2010 Elliott Ave Apt 9A, Seattle', 'picked_up', 1900, 399, 300, 2599, '2026-01-17T12:15:00Z'::timestamptz, NULL::timestamptz)
) AS v(order_number, customer_email, restaurant_slug, courier_email, delivery_address, status, subtotal_cents, delivery_fee_cents, tip_cents, total_cents, placed_at, delivered_at)
JOIN customers c ON c.email = v.customer_email
JOIN restaurants r ON r.slug = v.restaurant_slug
JOIN couriers co ON co.email = v.courier_email;

-- Use CTEs with RETURNING so two ramen bowls in FD-2026-0001 each get their own options.
WITH ramen_spicy AS (
  INSERT INTO order_items (order_id, restaurant_id, menu_item_id, item_name_snapshot, quantity, unit_price_cents, currency)
  SELECT o.id, o.restaurant_id, mi.id, mi.name, 1, mi.price_cents, o.currency
  FROM orders o
  JOIN menu_items mi ON mi.restaurant_id = o.restaurant_id AND mi.name = 'Tonkotsu Ramen'
  WHERE o.order_number = 'FD-2026-0001'
  RETURNING id, menu_item_id, currency
),
ramen_mild AS (
  INSERT INTO order_items (order_id, restaurant_id, menu_item_id, item_name_snapshot, quantity, unit_price_cents, currency)
  SELECT o.id, o.restaurant_id, mi.id, mi.name, 1, mi.price_cents, o.currency
  FROM orders o
  JOIN menu_items mi ON mi.restaurant_id = o.restaurant_id AND mi.name = 'Tonkotsu Ramen'
  WHERE o.order_number = 'FD-2026-0001'
  RETURNING id, menu_item_id, currency
),
gyoza AS (
  INSERT INTO order_items (order_id, restaurant_id, menu_item_id, item_name_snapshot, quantity, unit_price_cents, currency)
  SELECT o.id, o.restaurant_id, mi.id, mi.name, 1, mi.price_cents, o.currency
  FROM orders o
  JOIN menu_items mi ON mi.restaurant_id = o.restaurant_id AND mi.name = 'Pork Gyoza'
  WHERE o.order_number = 'FD-2026-0001'
  RETURNING id
),
burrito AS (
  INSERT INTO order_items (order_id, restaurant_id, menu_item_id, item_name_snapshot, quantity, unit_price_cents, currency)
  SELECT o.id, o.restaurant_id, mi.id, mi.name, 1, mi.price_cents, o.currency
  FROM orders o
  JOIN menu_items mi ON mi.restaurant_id = o.restaurant_id AND mi.name = 'Carne Asada Burrito'
  WHERE o.order_number = 'FD-2026-0002'
  RETURNING id, menu_item_id, currency
),
chips AS (
  INSERT INTO order_items (order_id, restaurant_id, menu_item_id, item_name_snapshot, quantity, unit_price_cents, currency)
  SELECT o.id, o.restaurant_id, mi.id, mi.name, 1, mi.price_cents, o.currency
  FROM orders o
  JOIN menu_items mi ON mi.restaurant_id = o.restaurant_id AND mi.name = 'Chips and Guacamole'
  WHERE o.order_number = 'FD-2026-0002'
  RETURNING id
),
pizza AS (
  INSERT INTO order_items (order_id, restaurant_id, menu_item_id, item_name_snapshot, quantity, unit_price_cents, currency)
  SELECT o.id, o.restaurant_id, mi.id, mi.name, 1, mi.price_cents, o.currency
  FROM orders o
  JOIN menu_items mi ON mi.restaurant_id = o.restaurant_id AND mi.name = 'Margherita Pizza'
  WHERE o.order_number = 'FD-2026-0003'
  RETURNING id, menu_item_id, currency
),
lunch_ramen AS (
  INSERT INTO order_items (order_id, restaurant_id, menu_item_id, item_name_snapshot, quantity, unit_price_cents, currency)
  SELECT o.id, o.restaurant_id, mi.id, mi.name, 1, mi.price_cents, o.currency
  FROM orders o
  JOIN menu_items mi ON mi.restaurant_id = o.restaurant_id AND mi.name = 'Tonkotsu Ramen'
  WHERE o.order_number = 'FD-2026-0004'
  RETURNING id, menu_item_id, currency
)
INSERT INTO order_item_options (order_item_id, menu_item_id, menu_item_option_id, option_name_snapshot, price_delta_cents, currency)
SELECT rs.id, rs.menu_item_id, mio.id, mio.option_name, mio.price_delta_cents, rs.currency
FROM ramen_spicy rs
JOIN menu_item_options mio ON mio.menu_item_id = rs.menu_item_id AND mio.option_name IN ('Spicy', 'Soft Boiled Egg')
UNION ALL
SELECT rm.id, rm.menu_item_id, mio.id, mio.option_name, mio.price_delta_cents, rm.currency
FROM ramen_mild rm
JOIN menu_item_options mio ON mio.menu_item_id = rm.menu_item_id AND mio.option_name = 'Mild'
UNION ALL
SELECT b.id, b.menu_item_id, mio.id, mio.option_name, mio.price_delta_cents, b.currency
FROM burrito b
JOIN menu_item_options mio ON mio.menu_item_id = b.menu_item_id AND mio.option_name IN ('Guacamole', 'Large')
UNION ALL
SELECT pz.id, pz.menu_item_id, mio.id, mio.option_name, mio.price_delta_cents, pz.currency
FROM pizza pz
JOIN menu_item_options mio ON mio.menu_item_id = pz.menu_item_id AND mio.option_name = 'Gluten Free'
UNION ALL
SELECT lr.id, lr.menu_item_id, mio.id, mio.option_name, mio.price_delta_cents, lr.currency
FROM lunch_ramen lr
JOIN menu_item_options mio ON mio.menu_item_id = lr.menu_item_id AND mio.option_name = 'Extra Chashu';

INSERT INTO order_status_events (order_id, status, changed_by, note, changed_at)
SELECT o.id, v.status, v.changed_by, v.note, v.changed_at
FROM (VALUES
  ('FD-2026-0001', 'placed', 'customer', 'Order submitted', '2026-01-16T18:10:00Z'::timestamptz),
  ('FD-2026-0001', 'accepted', 'restaurant', 'Kitchen confirmed', '2026-01-16T18:12:00Z'::timestamptz),
  ('FD-2026-0001', 'preparing', 'restaurant', 'Broth and noodles started', '2026-01-16T18:15:00Z'::timestamptz),
  ('FD-2026-0001', 'picked_up', 'courier', 'Picked up at counter', '2026-01-16T18:32:00Z'::timestamptz),
  ('FD-2026-0001', 'delivered', 'courier', 'Left at lobby desk', '2026-01-16T18:48:00Z'::timestamptz),
  ('FD-2026-0002', 'placed', 'customer', 'Order submitted', '2026-01-16T19:05:00Z'::timestamptz),
  ('FD-2026-0002', 'accepted', 'restaurant', 'Kitchen confirmed', '2026-01-16T19:07:00Z'::timestamptz),
  ('FD-2026-0002', 'picked_up', 'courier', 'En route by scooter', '2026-01-16T19:22:00Z'::timestamptz),
  ('FD-2026-0002', 'delivered', 'courier', 'Handed to customer', '2026-01-16T19:39:00Z'::timestamptz),
  ('FD-2026-0003', 'placed', 'customer', 'Order submitted', '2026-01-16T20:00:00Z'::timestamptz),
  ('FD-2026-0003', 'picked_up', 'courier', 'Picked up hot', '2026-01-16T20:25:00Z'::timestamptz),
  ('FD-2026-0003', 'delivered', 'courier', 'Delivered at front door', '2026-01-16T20:42:00Z'::timestamptz),
  ('FD-2026-0004', 'placed', 'customer', 'Order submitted', '2026-01-17T12:15:00Z'::timestamptz),
  ('FD-2026-0004', 'preparing', 'restaurant', 'Order on the line', '2026-01-17T12:19:00Z'::timestamptz),
  ('FD-2026-0004', 'picked_up', 'courier', 'Heading north on Elliott Ave', '2026-01-17T12:34:00Z'::timestamptz)
) AS v(order_number, status, changed_by, note, changed_at)
JOIN orders o ON o.order_number = v.order_number;

INSERT INTO ratings (order_id, customer_id, restaurant_id, courier_id, restaurant_rating, courier_rating, comment, created_at)
SELECT o.id, o.customer_id, o.restaurant_id, o.courier_id, v.restaurant_rating, v.courier_rating, v.comment, v.created_at
FROM (VALUES
  ('FD-2026-0001', 5, 5, 'Broth arrived piping hot and Maya was super fast.', '2026-01-16T19:20:00Z'::timestamptz),
  ('FD-2026-0002', 4, 5, 'Great burrito, slightly light on salsa.', '2026-01-16T20:10:00Z'::timestamptz),
  ('FD-2026-0003', 5, 4, 'Crust stayed crisp even after delivery.', '2026-01-16T21:15:00Z'::timestamptz)
) AS v(order_number, restaurant_rating, courier_rating, comment, created_at)
JOIN orders o ON o.order_number = v.order_number;

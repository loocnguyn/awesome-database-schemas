-- A restaurant cannot have overlapping opening hours on the same day.
DO $$
BEGIN
  INSERT INTO restaurant_hours (restaurant_id, day_of_week, open_minutes)
  SELECT id, 1, int4range(800, 1100, '[)')
  FROM restaurants
  WHERE slug = 'noodle-house';
  RAISE EXCEPTION 'accepted bad data: overlapping restaurant hours';
EXCEPTION
  WHEN exclusion_violation THEN NULL;
END $$;

-- An order cannot include a menu item from a different restaurant.
DO $$
BEGIN
  INSERT INTO order_items (order_id, restaurant_id, menu_item_id, item_name_snapshot, quantity, unit_price_cents, currency)
  SELECT o.id, o.restaurant_id, mi.id, mi.name, 1, mi.price_cents, o.currency
  FROM orders o
  JOIN restaurants other_r ON other_r.slug = 'brick-oven-pizza'
  JOIN menu_items mi ON mi.restaurant_id = other_r.id AND mi.name = 'Margherita Pizza'
  WHERE o.order_number = 'FD-2026-0001';
  RAISE EXCEPTION 'accepted bad data: menu item from another restaurant';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- An order cannot be picked up without an assigned courier.
DO $$
BEGIN
  INSERT INTO orders (order_number, customer_id, restaurant_id, courier_id, delivery_address, status, currency, subtotal_cents, delivery_fee_cents, tip_cents, total_cents)
  SELECT 'FD-2026-NOCOURIER', c.id, r.id, NULL, '500 First Ave, Seattle', 'picked_up', r.currency, 1550, 399, 200, 2149
  FROM customers c
  JOIN restaurants r ON r.slug = 'noodle-house'
  WHERE c.email = 'elena.rossi@example.com';
  RAISE EXCEPTION 'accepted bad data: picked_up order without courier';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A courier cannot hold two picked_up orders at the same time.
DO $$
BEGIN
  INSERT INTO orders (order_number, customer_id, restaurant_id, courier_id, delivery_address, status, currency, subtotal_cents, delivery_fee_cents, tip_cents, total_cents)
  SELECT 'FD-2026-DUPPICKUP', c.id, r.id, co.id, '500 First Ave, Seattle', 'picked_up', r.currency, 1550, 399, 200, 2149
  FROM customers c
  JOIN restaurants r ON r.slug = 'noodle-house'
  JOIN couriers co ON co.email = 'maya.lin@example.com'
  WHERE c.email = 'elena.rossi@example.com';
  RAISE EXCEPTION 'accepted bad data: courier with two picked_up orders';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A customer cannot rate a courier who did not deliver the order.
DO $$
BEGIN
  INSERT INTO ratings (order_id, customer_id, restaurant_id, courier_id, restaurant_rating, courier_rating, comment)
  SELECT o.id, o.customer_id, o.restaurant_id, wrong_courier.id, 5, 5, 'Wrong courier'
  FROM orders o
  JOIN couriers wrong_courier ON wrong_courier.email = 'diego.morales@example.com'
  WHERE o.order_number = 'FD-2026-0004';
  RAISE EXCEPTION 'accepted bad data: rating for wrong courier';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- A restaurant rating must be between 1 and 5.
DO $$
BEGIN
  INSERT INTO ratings (order_id, customer_id, restaurant_id, courier_id, restaurant_rating, courier_rating, comment)
  SELECT o.id, o.customer_id, o.restaurant_id, o.courier_id, 6, 5, 'Out of range'
  FROM orders o
  WHERE o.order_number = 'FD-2026-0004';
  RAISE EXCEPTION 'accepted bad data: rating above 5';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

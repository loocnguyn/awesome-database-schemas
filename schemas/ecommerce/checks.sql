-- A variant cannot have negative stock.
DO $$
BEGIN
  INSERT INTO product_variants (product_id, sku, title, price_cents, currency, stock_quantity)
  SELECT id, 'RSJ-XS-BLK', 'XS / Black', 14900, 'USD', -1
  FROM products
  WHERE slug = 'rain-shell-jacket';
  RAISE EXCEPTION 'accepted bad data: negative stock quantity';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A customer cannot have two open carts at the same time.
DO $$
BEGIN
  INSERT INTO carts (customer_id, status, currency)
  SELECT id, 'open', 'USD'
  FROM customers
  WHERE email = 'claire.bennett@example.com';
  RAISE EXCEPTION 'accepted bad data: second open cart';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- An order cannot have two captured payments.
DO $$
BEGIN
  INSERT INTO payments (order_id, provider, provider_ref, amount_cents, currency, status, captured_at)
  SELECT id, 'stripe', 'pi_2026_0001_dup', total_cents, currency, 'captured', '2026-01-10T14:25:00Z'
  FROM orders
  WHERE order_number = 'ORD-2026-0001';
  RAISE EXCEPTION 'accepted bad data: duplicate captured payment';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- An order total must equal subtotal plus shipping.
DO $$
BEGIN
  INSERT INTO orders (order_number, customer_id, shipping_address_id, status, currency, subtotal_cents, shipping_cents, total_cents)
  SELECT 'ORD-2026-BAD', c.id, a.id, 'pending', 'USD', 10000, 500, 9999
  FROM customers c
  JOIN addresses a ON a.customer_id = c.id AND a.is_default
  WHERE c.email = 'claire.bennett@example.com';
  RAISE EXCEPTION 'accepted bad data: mismatched order total';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A customer cannot review a product using another buyer's order.
DO $$
BEGIN
  INSERT INTO reviews (product_id, customer_id, order_id, order_item_id, rating, title, body)
  SELECT oi.product_id, non_buyer.id, o.id, oi.id, 1, 'Never bought this', 'Should be rejected.'
  FROM orders o
  JOIN order_items oi ON oi.order_id = o.id AND oi.sku_snapshot = 'RSJ-M-NVY'
  JOIN customers non_buyer ON non_buyer.email = 'marcus.chen@example.com'
  WHERE o.order_number = 'ORD-2026-0001';
  RAISE EXCEPTION 'accepted bad data: review by non-buyer';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- A buyer cannot submit a second review for the same product.
DO $$
BEGIN
  INSERT INTO reviews (product_id, customer_id, order_id, order_item_id, rating, title, body)
  SELECT oi.product_id, o.customer_id, o.id, oi.id, 4, 'Second review', 'Duplicate review.'
  FROM orders o
  JOIN order_items oi ON oi.order_id = o.id AND oi.sku_snapshot = 'RSJ-M-NVY'
  WHERE o.order_number = 'ORD-2026-0001';
  RAISE EXCEPTION 'accepted bad data: duplicate product review';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

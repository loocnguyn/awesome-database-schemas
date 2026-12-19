INSERT INTO customers (email, full_name, created_at) VALUES
  ('claire.bennett@example.com', 'Claire Bennett', '2026-01-05T10:00:00Z'),
  ('marcus.chen@example.com', 'Marcus Chen', '2026-01-06T12:30:00Z'),
  ('priya.patel@example.com', 'Priya Patel', '2026-01-07T09:15:00Z'),
  ('david.okafor@example.com', 'David Okafor', '2026-01-08T16:45:00Z');

INSERT INTO addresses (customer_id, label, recipient_name, line1, line2, city, postal_code, country_code, is_default, created_at)
SELECT c.id, v.label, v.recipient_name, v.line1, v.line2, v.city, v.postal_code, v.country_code, v.is_default, v.created_at
FROM (VALUES
  ('claire.bennett@example.com', 'Home', 'Claire Bennett', '412 Maple Street', 'Apt 3B', 'Portland', '97205', 'US', true, '2026-01-05T10:05:00Z'::timestamptz),
  ('claire.bennett@example.com', 'Office', 'Claire Bennett', '800 Burnside Ave', 'Suite 400', 'Portland', '97209', 'US', false, '2026-01-05T10:06:00Z'::timestamptz),
  ('marcus.chen@example.com', 'Home', 'Marcus Chen', '1950 Pine Road', NULL, 'Seattle', '98101', 'US', true, '2026-01-06T12:35:00Z'::timestamptz),
  ('priya.patel@example.com', 'Home', 'Priya Patel', '74 Cedar Lane', NULL, 'Austin', '78701', 'US', true, '2026-01-07T09:20:00Z'::timestamptz),
  ('david.okafor@example.com', 'Home', 'David Okafor', '230 Oak Boulevard', 'Unit 12', 'Denver', '80202', 'US', true, '2026-01-08T16:50:00Z'::timestamptz)
) AS v(email, label, recipient_name, line1, line2, city, postal_code, country_code, is_default, created_at)
JOIN customers c ON c.email = v.email;

INSERT INTO categories (parent_id, slug, name) VALUES
  (NULL, 'apparel', 'Apparel'),
  (NULL, 'accessories', 'Accessories');

INSERT INTO categories (parent_id, slug, name)
SELECT p.id, v.slug, v.name
FROM (VALUES
  ('apparel', 'outerwear', 'Outerwear'),
  ('apparel', 'footwear', 'Footwear')
) AS v(parent_slug, slug, name)
JOIN categories p ON p.slug = v.parent_slug;

INSERT INTO products (category_id, slug, name, description, status, created_at)
SELECT cat.id, v.slug, v.name, v.description, v.status, v.created_at
FROM (VALUES
  ('outerwear', 'rain-shell-jacket', 'Rain Shell Jacket', 'Waterproof three-layer shell for wet weather.', 'active', '2026-01-02T08:00:00Z'::timestamptz),
  ('outerwear', 'merino-crew-sweater', 'Merino Crew Sweater', 'Midweight merino wool knit.', 'active', '2026-01-02T08:10:00Z'::timestamptz),
  ('footwear', 'trail-runner-shoe', 'Trail Runner Shoe', 'Grippy outsole built for dirt paths.', 'active', '2026-01-02T08:20:00Z'::timestamptz),
  ('accessories', 'canvas-daypack', 'Canvas Daypack', 'Waxed 20L pack with laptop sleeve.', 'active', '2026-01-02T08:30:00Z'::timestamptz),
  ('accessories', 'wool-beanie', 'Wool Beanie', 'Ribbed winter knit hat.', 'draft', '2026-01-02T08:40:00Z'::timestamptz)
) AS v(category_slug, slug, name, description, status, created_at)
JOIN categories cat ON cat.slug = v.category_slug;

INSERT INTO product_variants (product_id, sku, title, price_cents, currency, stock_quantity, is_active, created_at)
SELECT p.id, v.sku, v.title, v.price_cents, v.currency, v.stock_quantity, v.is_active, v.created_at
FROM (VALUES
  ('rain-shell-jacket', 'RSJ-M-NVY', 'Medium / Navy', 14900, 'USD', 18, true, '2026-01-02T09:00:00Z'::timestamptz),
  ('rain-shell-jacket', 'RSJ-L-OLV', 'Large / Olive', 14900, 'USD', 7, true, '2026-01-02T09:01:00Z'::timestamptz),
  ('merino-crew-sweater', 'MCS-S-GRY', 'Small / Heather Gray', 9800, 'USD', 12, true, '2026-01-02T09:02:00Z'::timestamptz),
  ('merino-crew-sweater', 'MCS-M-GRY', 'Medium / Heather Gray', 9800, 'USD', 4, true, '2026-01-02T09:03:00Z'::timestamptz),
  ('trail-runner-shoe', 'TRS-9-BLK', 'Size 9 / Black', 13500, 'USD', 15, true, '2026-01-02T09:04:00Z'::timestamptz),
  ('trail-runner-shoe', 'TRS-10-BLK', 'Size 10 / Black', 13500, 'USD', 0, true, '2026-01-02T09:05:00Z'::timestamptz),
  ('canvas-daypack', 'CDP-OS-TAN', 'One Size / Tan', 7500, 'USD', 22, true, '2026-01-02T09:06:00Z'::timestamptz),
  ('wool-beanie', 'WBN-OS-CHR', 'One Size / Charcoal', 3200, 'USD', 30, false, '2026-01-02T09:07:00Z'::timestamptz)
) AS v(product_slug, sku, title, price_cents, currency, stock_quantity, is_active, created_at)
JOIN products p ON p.slug = v.product_slug;

INSERT INTO carts (customer_id, status, currency, updated_at)
SELECT c.id, v.status, v.currency, v.updated_at
FROM (VALUES
  ('claire.bennett@example.com', 'checked_out', 'USD', '2026-01-10T14:19:00Z'::timestamptz),
  ('claire.bennett@example.com', 'open', 'USD', '2026-01-21T10:00:00Z'::timestamptz),
  ('marcus.chen@example.com', 'open', 'USD', '2026-01-21T11:30:00Z'::timestamptz),
  ('priya.patel@example.com', 'abandoned', 'USD', '2026-01-18T15:00:00Z'::timestamptz),
  ('david.okafor@example.com', 'open', 'USD', '2026-01-21T13:00:00Z'::timestamptz)
) AS v(email, status, currency, updated_at)
JOIN customers c ON c.email = v.email;

INSERT INTO cart_items (cart_id, product_variant_id, quantity, added_at)
SELECT ct.id, pv.id, v.quantity, v.added_at
FROM (VALUES
  ('claire.bennett@example.com', 'CDP-OS-TAN', 1, '2026-01-21T09:55:00Z'::timestamptz),
  ('claire.bennett@example.com', 'MCS-M-GRY', 1, '2026-01-21T10:00:00Z'::timestamptz),
  ('marcus.chen@example.com', 'TRS-9-BLK', 1, '2026-01-21T11:30:00Z'::timestamptz),
  ('david.okafor@example.com', 'RSJ-L-OLV', 2, '2026-01-21T13:00:00Z'::timestamptz)
) AS v(email, sku, quantity, added_at)
JOIN customers c ON c.email = v.email
JOIN carts ct ON ct.customer_id = c.id AND ct.status = 'open'
JOIN product_variants pv ON pv.sku = v.sku;

INSERT INTO orders (order_number, customer_id, shipping_address_id, status, currency, subtotal_cents, shipping_cents, total_cents, placed_at)
SELECT v.order_number, c.id, a.id, v.status, v.currency, v.subtotal_cents, v.shipping_cents, v.total_cents, v.placed_at
FROM (VALUES
  ('ORD-2026-0001', 'claire.bennett@example.com', 'Home', 'delivered', 'USD', 20400, 800, 21200, '2026-01-10T14:20:00Z'::timestamptz),
  ('ORD-2026-0002', 'marcus.chen@example.com', 'Home', 'delivered', 'USD', 13500, 0, 13500, '2026-01-14T09:15:00Z'::timestamptz),
  ('ORD-2026-0003', 'priya.patel@example.com', 'Home', 'paid', 'USD', 19600, 600, 20200, '2026-01-20T18:45:00Z'::timestamptz),
  ('ORD-2026-0004', 'david.okafor@example.com', 'Home', 'shipped', 'USD', 14900, 800, 15700, '2026-01-19T11:30:00Z'::timestamptz)
) AS v(order_number, email, address_label, status, currency, subtotal_cents, shipping_cents, total_cents, placed_at)
JOIN customers c ON c.email = v.email
JOIN addresses a ON a.customer_id = c.id AND a.label = v.address_label;

INSERT INTO order_items (order_id, product_id, product_variant_id, sku_snapshot, title_snapshot, quantity, unit_price_cents, currency, line_total_cents)
SELECT o.id, pv.product_id, pv.id, pv.sku, v.title_snapshot, v.quantity, v.unit_price_cents, o.currency, v.unit_price_cents * v.quantity
FROM (VALUES
  ('ORD-2026-0001', 'RSJ-M-NVY', 'Rain Shell Jacket - Medium / Navy', 1, 12900),
  ('ORD-2026-0001', 'CDP-OS-TAN', 'Canvas Daypack - One Size / Tan', 1, 7500),
  ('ORD-2026-0002', 'TRS-9-BLK', 'Trail Runner Shoe - Size 9 / Black', 1, 13500),
  ('ORD-2026-0003', 'MCS-S-GRY', 'Merino Crew Sweater - Small / Heather Gray', 2, 9800),
  ('ORD-2026-0004', 'RSJ-L-OLV', 'Rain Shell Jacket - Large / Olive', 1, 14900)
) AS v(order_number, sku, title_snapshot, quantity, unit_price_cents)
JOIN orders o ON o.order_number = v.order_number
JOIN product_variants pv ON pv.sku = v.sku;

INSERT INTO payments (order_id, provider, provider_ref, amount_cents, currency, status, created_at, captured_at)
SELECT o.id, v.provider, v.provider_ref, v.amount_cents, o.currency, v.status, v.created_at, v.captured_at
FROM (VALUES
  ('ORD-2026-0001', 'stripe', 'pi_2026_0001_fail', 21200, 'failed', '2026-01-10T14:20:10Z'::timestamptz, NULL::timestamptz),
  ('ORD-2026-0001', 'stripe', 'pi_2026_0001_ok', 21200, 'captured', '2026-01-10T14:20:45Z'::timestamptz, '2026-01-10T14:21:00Z'::timestamptz),
  ('ORD-2026-0002', 'paypal', 'pp_2026_0002_ok', 13500, 'captured', '2026-01-14T09:15:20Z'::timestamptz, '2026-01-14T09:16:00Z'::timestamptz),
  ('ORD-2026-0003', 'stripe', 'pi_2026_0003_ok', 20200, 'captured', '2026-01-20T18:45:15Z'::timestamptz, '2026-01-20T18:46:00Z'::timestamptz),
  ('ORD-2026-0004', 'stripe', 'pi_2026_0004_ok', 15700, 'captured', '2026-01-19T11:30:30Z'::timestamptz, '2026-01-19T11:31:00Z'::timestamptz)
) AS v(order_number, provider, provider_ref, amount_cents, status, created_at, captured_at)
JOIN orders o ON o.order_number = v.order_number;

INSERT INTO shipments (order_id, carrier, tracking_number, status, shipped_at, delivered_at)
SELECT o.id, v.carrier, v.tracking_number, v.status, v.shipped_at, v.delivered_at
FROM (VALUES
  ('ORD-2026-0001', 'UPS', '1Z999AA10123456784', 'delivered', '2026-01-11T10:00:00Z'::timestamptz, '2026-01-14T16:30:00Z'::timestamptz),
  ('ORD-2026-0002', 'USPS', '9400111899223100012345', 'delivered', '2026-01-15T08:00:00Z'::timestamptz, '2026-01-18T13:10:00Z'::timestamptz),
  ('ORD-2026-0004', 'FedEx', '789012345678', 'in_transit', '2026-01-20T09:00:00Z'::timestamptz, NULL::timestamptz)
) AS v(order_number, carrier, tracking_number, status, shipped_at, delivered_at)
JOIN orders o ON o.order_number = v.order_number;

INSERT INTO reviews (product_id, customer_id, order_id, order_item_id, rating, title, body, created_at)
SELECT oi.product_id, o.customer_id, o.id, oi.id, v.rating, v.title, v.body, v.created_at
FROM (VALUES
  ('ORD-2026-0001', 'RSJ-M-NVY', 5, 'Keeps rain out', 'Wore it in heavy Portland rain for two hours and stayed dry.', '2026-01-16T19:00:00Z'::timestamptz),
  ('ORD-2026-0001', 'CDP-OS-TAN', 4, 'Sturdy everyday pack', 'Great canvas weight; I wish it had a second outer pocket.', '2026-01-16T19:05:00Z'::timestamptz),
  ('ORD-2026-0002', 'TRS-9-BLK', 5, 'Solid grip on wet trails', 'True to size right out of the box.', '2026-01-19T14:00:00Z'::timestamptz)
) AS v(order_number, sku, rating, title, body, created_at)
JOIN orders o ON o.order_number = v.order_number
JOIN order_items oi ON oi.order_id = o.id AND oi.sku_snapshot = v.sku;

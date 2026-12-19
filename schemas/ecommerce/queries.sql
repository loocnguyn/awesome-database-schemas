-- Category page: active products in outerwear with price range, stock, and rating.
SELECT
  p.slug,
  p.name,
  vs.min_price_cents,
  vs.max_price_cents,
  vs.total_stock,
  rs.avg_rating,
  COALESCE(rs.review_count, 0) AS review_count
FROM products p
JOIN categories c ON c.id = p.category_id
JOIN LATERAL (
  SELECT
    MIN(pv.price_cents) AS min_price_cents,
    MAX(pv.price_cents) AS max_price_cents,
    SUM(pv.stock_quantity) AS total_stock
  FROM product_variants pv
  WHERE pv.product_id = p.id
    AND pv.is_active
) vs ON vs.min_price_cents IS NOT NULL
LEFT JOIN LATERAL (
  SELECT
    ROUND(AVG(r.rating), 2) AS avg_rating,
    COUNT(*) AS review_count
  FROM reviews r
  WHERE r.product_id = p.id
) rs ON true
WHERE c.slug = 'outerwear'
  AND p.status = 'active'
ORDER BY p.name;

-- Cart screen: open cart lines for a customer with current catalog prices.
SELECT
  pv.sku,
  p.name AS product_name,
  pv.title AS variant_title,
  ci.quantity,
  pv.price_cents AS current_unit_price_cents,
  ci.quantity * pv.price_cents AS line_total_cents,
  pv.currency,
  pv.stock_quantity >= ci.quantity AS in_stock
FROM customers cu
JOIN carts ct ON ct.customer_id = cu.id AND ct.status = 'open'
JOIN cart_items ci ON ci.cart_id = ct.id
JOIN product_variants pv ON pv.id = ci.product_variant_id
JOIN products p ON p.id = pv.product_id
WHERE cu.email = 'claire.bennett@example.com'
ORDER BY ci.added_at;

-- Customer account: order history with item count and captured payment status.
SELECT
  o.order_number,
  o.status,
  o.total_cents,
  o.currency,
  o.placed_at,
  oi_stats.line_count,
  oi_stats.item_count,
  pay.status AS captured_payment_status
FROM orders o
JOIN customers cu ON cu.id = o.customer_id
JOIN LATERAL (
  SELECT
    COUNT(*) AS line_count,
    COALESCE(SUM(oi.quantity), 0) AS item_count
  FROM order_items oi
  WHERE oi.order_id = o.id
) oi_stats ON true
LEFT JOIN payments pay ON pay.order_id = o.id AND pay.status = 'captured'
WHERE cu.email = 'claire.bennett@example.com'
ORDER BY o.placed_at DESC;

-- Order receipt: compare stored purchase-time prices against current variant prices.
SELECT
  o.order_number,
  oi.sku_snapshot,
  oi.title_snapshot,
  oi.quantity,
  oi.unit_price_cents AS paid_unit_price_cents,
  pv.price_cents AS current_unit_price_cents,
  oi.line_total_cents,
  oi.currency
FROM orders o
JOIN order_items oi ON oi.order_id = o.id
JOIN product_variants pv ON pv.id = oi.product_variant_id
WHERE o.order_number = 'ORD-2026-0001'
ORDER BY oi.id;

-- Product page: verified buyer reviews ordered newest first.
SELECT
  r.rating,
  r.title,
  r.body,
  cu.full_name AS reviewer_name,
  o.placed_at AS purchased_at,
  r.created_at AS reviewed_at
FROM reviews r
JOIN products p ON p.id = r.product_id
JOIN customers cu ON cu.id = r.customer_id
JOIN orders o ON o.id = r.order_id
WHERE p.slug = 'rain-shell-jacket'
ORDER BY r.created_at DESC;

-- Warehouse fulfillment job: paid orders waiting for a shipment to be created.
SELECT
  o.order_number,
  o.placed_at,
  cu.full_name AS customer_name,
  a.city,
  a.country_code,
  o.total_cents,
  o.currency
FROM orders o
JOIN customers cu ON cu.id = o.customer_id
JOIN addresses a ON a.id = o.shipping_address_id
LEFT JOIN shipments s ON s.order_id = o.id
WHERE o.status = 'paid'
  AND s.id IS NULL
ORDER BY o.placed_at ASC;

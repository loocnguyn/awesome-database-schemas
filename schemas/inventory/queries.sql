-- Operations dashboard: current stock and inventory value by warehouse and SKU.
SELECT
  w.code AS warehouse_code,
  i.sku,
  i.name,
  sb.quantity_on_hand,
  i.unit_cost_cents,
  sb.quantity_on_hand * i.unit_cost_cents AS stock_value_cents,
  i.currency
FROM stock_balances sb
JOIN warehouses w ON w.id = sb.warehouse_id
JOIN items i ON i.id = sb.item_id
WHERE w.is_active
  AND i.is_active
ORDER BY w.code, i.sku;

-- Replenishment job: warehouse items below reorder point with open PO quantities.
SELECT
  w.code AS warehouse_code,
  i.sku,
  i.name,
  sb.quantity_on_hand,
  i.reorder_point,
  COALESCE(incoming.open_po_qty, 0) AS incoming_po_qty
FROM stock_balances sb
JOIN warehouses w ON w.id = sb.warehouse_id
JOIN items i ON i.id = sb.item_id
LEFT JOIN LATERAL (
  SELECT SUM(poi.ordered_qty - poi.received_qty) AS open_po_qty
  FROM purchase_order_items poi
  JOIN purchase_orders po ON po.id = poi.purchase_order_id
  WHERE po.warehouse_id = sb.warehouse_id
    AND poi.item_id = sb.item_id
    AND po.status IN ('ordered', 'partially_received')
) incoming ON true
WHERE sb.quantity_on_hand < i.reorder_point
ORDER BY (i.reorder_point - sb.quantity_on_hand) DESC;

-- Audit screen: append-only movement history with running balance for one SKU at one warehouse.
SELECT
  sm.created_at,
  sm.movement_type,
  sm.reference_code,
  sm.quantity_delta,
  SUM(sm.quantity_delta) OVER (ORDER BY sm.created_at, sm.id) AS running_balance,
  sm.note
FROM stock_movements sm
JOIN warehouses w ON w.id = sm.warehouse_id
JOIN items i ON i.id = sm.item_id
WHERE w.code = 'WH-WEST'
  AND i.sku = 'BOLT-M8-100'
ORDER BY sm.created_at, sm.id;

-- Receiving dock: open purchase order lines that still have units waiting to arrive.
SELECT
  po.po_number,
  s.name AS supplier_name,
  w.code AS destination_warehouse,
  po.expected_at,
  i.sku,
  poi.ordered_qty,
  poi.received_qty,
  poi.ordered_qty - poi.received_qty AS remaining_qty
FROM purchase_orders po
JOIN suppliers s ON s.id = po.supplier_id
JOIN warehouses w ON w.id = po.warehouse_id
JOIN purchase_order_items poi ON poi.purchase_order_id = po.id
JOIN items i ON i.id = poi.item_id
WHERE po.status IN ('ordered', 'partially_received')
  AND poi.received_qty < poi.ordered_qty
ORDER BY po.expected_at, po.po_number;

-- Logistics screen: transfers currently in transit between warehouses.
SELECT
  t.transfer_number,
  src.code AS source_warehouse,
  dst.code AS destination_warehouse,
  t.shipped_at,
  i.sku,
  ti.quantity
FROM transfers t
JOIN warehouses src ON src.id = t.source_warehouse_id
JOIN warehouses dst ON dst.id = t.destination_warehouse_id
JOIN transfer_items ti ON ti.transfer_id = t.id
JOIN items i ON i.id = ti.item_id
WHERE t.status = 'in_transit'
ORDER BY t.shipped_at;

-- Nightly audit job: verify cached stock_balances equal the sum of stock_movements.
SELECT
  w.code AS warehouse_code,
  i.sku,
  sb.quantity_on_hand AS balance_qty,
  SUM(sm.quantity_delta) AS ledger_qty,
  sb.quantity_on_hand - SUM(sm.quantity_delta) AS variance
FROM stock_balances sb
JOIN warehouses w ON w.id = sb.warehouse_id
JOIN items i ON i.id = sb.item_id
JOIN stock_movements sm ON sm.warehouse_id = sb.warehouse_id AND sm.item_id = sb.item_id
GROUP BY w.code, i.sku, sb.quantity_on_hand
ORDER BY w.code, i.sku;

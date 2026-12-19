INSERT INTO warehouses (code, name, city, country_code, is_active, created_at) VALUES
  ('WH-WEST', 'West Coast Hub', 'Oakland', 'US', true, '2026-01-01T08:00:00Z'),
  ('WH-EAST', 'East Coast Hub', 'Newark', 'US', true, '2026-01-01T08:05:00Z'),
  ('WH-MID', 'Midwest Depot', 'Chicago', 'US', true, '2026-01-01T08:10:00Z');

INSERT INTO suppliers (code, name, contact_email, created_at) VALUES
  ('SUP-APEX', 'Apex Hardware Co', 'orders@apex-hardware.example.com', '2026-01-01T09:00:00Z'),
  ('SUP-NORD', 'Nordic Packaging Ltd', 'sales@nordic-pack.example.com', '2026-01-01T09:05:00Z'),
  ('SUP-SOLAR', 'Solaris Components Inc', 'supply@solaris-comp.example.com', '2026-01-01T09:10:00Z');

INSERT INTO items (sku, name, unit_of_measure, reorder_point, unit_cost_cents, currency, is_active, created_at) VALUES
  ('BOLT-M8-100', 'M8 Steel Bolt Pack', 'box', 40, 1250, 'USD', true, '2026-01-02T08:00:00Z'),
  ('TAPE-CLR-48', 'Clear Packing Tape 48mm', 'each', 100, 320, 'USD', true, '2026-01-02T08:05:00Z'),
  ('BOX-MED-18', 'Medium Corrugated Box', 'each', 80, 185, 'USD', true, '2026-01-02T08:10:00Z'),
  ('SENS-TMP-02', 'Temperature Sensor Module', 'each', 25, 2400, 'USD', true, '2026-01-02T08:15:00Z'),
  ('CABL-USB-2M', 'Braided USB-C Cable 2m', 'each', 50, 650, 'USD', true, '2026-01-02T08:20:00Z');

INSERT INTO purchase_orders (po_number, supplier_id, warehouse_id, status, currency, ordered_at, expected_at, created_at)
SELECT v.po_number, s.id, w.id, v.status, v.currency, v.ordered_at, v.expected_at, v.created_at
FROM (VALUES
  ('PO-2026-101', 'SUP-APEX', 'WH-WEST', 'received', 'USD', '2026-01-03T09:00:00Z'::timestamptz, '2026-01-08T17:00:00Z'::timestamptz, '2026-01-03T08:45:00Z'::timestamptz),
  ('PO-2026-102', 'SUP-NORD', 'WH-WEST', 'received', 'USD', '2026-01-04T10:00:00Z'::timestamptz, '2026-01-09T17:00:00Z'::timestamptz, '2026-01-04T09:30:00Z'::timestamptz),
  ('PO-2026-103', 'SUP-SOLAR', 'WH-EAST', 'partially_received', 'USD', '2026-01-06T11:00:00Z'::timestamptz, '2026-01-15T17:00:00Z'::timestamptz, '2026-01-06T10:30:00Z'::timestamptz),
  ('PO-2026-104', 'SUP-NORD', 'WH-MID', 'ordered', 'USD', '2026-01-18T08:30:00Z'::timestamptz, '2026-01-25T17:00:00Z'::timestamptz, '2026-01-18T08:00:00Z'::timestamptz)
) AS v(po_number, supplier_code, warehouse_code, status, currency, ordered_at, expected_at, created_at)
JOIN suppliers s ON s.code = v.supplier_code
JOIN warehouses w ON w.code = v.warehouse_code;

INSERT INTO purchase_order_items (purchase_order_id, item_id, ordered_qty, received_qty, unit_cost_cents, currency)
SELECT po.id, i.id, v.ordered_qty, v.received_qty, v.unit_cost_cents, po.currency
FROM (VALUES
  ('PO-2026-101', 'BOLT-M8-100', 120, 120, 1250),
  ('PO-2026-102', 'TAPE-CLR-48', 250, 250, 320),
  ('PO-2026-102', 'BOX-MED-18', 200, 200, 185),
  ('PO-2026-103', 'SENS-TMP-02', 60, 40, 2400),
  ('PO-2026-103', 'CABL-USB-2M', 100, 100, 650),
  ('PO-2026-104', 'BOX-MED-18', 150, 0, 185)
) AS v(po_number, sku, ordered_qty, received_qty, unit_cost_cents)
JOIN purchase_orders po ON po.po_number = v.po_number
JOIN items i ON i.sku = v.sku;

INSERT INTO transfers (transfer_number, source_warehouse_id, destination_warehouse_id, status, shipped_at, received_at, created_at)
SELECT v.transfer_number, src.id, dst.id, v.status, v.shipped_at, v.received_at, v.created_at
FROM (VALUES
  ('TR-2026-001', 'WH-WEST', 'WH-EAST', 'completed', '2026-01-11T08:00:00Z'::timestamptz, '2026-01-14T15:00:00Z'::timestamptz, '2026-01-10T14:00:00Z'::timestamptz),
  ('TR-2026-002', 'WH-WEST', 'WH-MID', 'in_transit', '2026-01-19T09:00:00Z'::timestamptz, NULL::timestamptz, '2026-01-18T16:00:00Z'::timestamptz),
  ('TR-2026-003', 'WH-EAST', 'WH-MID', 'requested', NULL::timestamptz, NULL::timestamptz, '2026-01-20T11:00:00Z'::timestamptz)
) AS v(transfer_number, src_code, dst_code, status, shipped_at, received_at, created_at)
JOIN warehouses src ON src.code = v.src_code
JOIN warehouses dst ON dst.code = v.dst_code;

INSERT INTO transfer_items (transfer_id, item_id, quantity)
SELECT t.id, i.id, v.quantity
FROM (VALUES
  ('TR-2026-001', 'BOLT-M8-100', 40),
  ('TR-2026-001', 'TAPE-CLR-48', 80),
  ('TR-2026-002', 'BOX-MED-18', 130),
  ('TR-2026-003', 'CABL-USB-2M', 30)
) AS v(transfer_number, sku, quantity)
JOIN transfers t ON t.transfer_number = v.transfer_number
JOIN items i ON i.sku = v.sku;

-- Post initial receipts first so stock_balances are funded before outbound movements run.
INSERT INTO stock_movements (warehouse_id, item_id, movement_type, quantity_delta, unit_cost_cents, currency, purchase_order_id, transfer_id, reference_code, note, created_at)
SELECT w.id, i.id, 'purchase_receipt', v.quantity_delta, v.unit_cost_cents, 'USD', po.id, NULL, v.reference_code, v.note, v.created_at
FROM (VALUES
  ('WH-WEST', 'BOLT-M8-100', 120, 1250, 'PO-2026-101', 'RCV-101-1', 'Full PO receipt', '2026-01-08T10:00:00Z'::timestamptz),
  ('WH-WEST', 'TAPE-CLR-48', 250, 320, 'PO-2026-102', 'RCV-102-1', 'Full PO receipt', '2026-01-09T11:00:00Z'::timestamptz),
  ('WH-WEST', 'BOX-MED-18', 200, 185, 'PO-2026-102', 'RCV-102-2', 'Full PO receipt', '2026-01-09T11:05:00Z'::timestamptz),
  ('WH-EAST', 'SENS-TMP-02', 40, 2400, 'PO-2026-103', 'RCV-103-1', 'First pallet received', '2026-01-12T14:00:00Z'::timestamptz),
  ('WH-EAST', 'CABL-USB-2M', 100, 650, 'PO-2026-103', 'RCV-103-2', 'Full cable line received', '2026-01-12T14:10:00Z'::timestamptz)
) AS v(warehouse_code, sku, quantity_delta, unit_cost_cents, po_number, reference_code, note, created_at)
JOIN warehouses w ON w.code = v.warehouse_code
JOIN items i ON i.sku = v.sku
JOIN purchase_orders po ON po.po_number = v.po_number;

INSERT INTO stock_movements (warehouse_id, item_id, movement_type, quantity_delta, unit_cost_cents, currency, purchase_order_id, transfer_id, reference_code, note, created_at)
SELECT w.id, i.id, v.movement_type, v.quantity_delta, v.unit_cost_cents, 'USD', NULL, t.id, v.reference_code, v.note, v.created_at
FROM (VALUES
  ('WH-WEST', 'BOLT-M8-100', 'transfer_out', -40, 1250, 'TR-2026-001', 'TR-001-OUT-1', 'Dispatched to Newark', '2026-01-11T08:00:00Z'::timestamptz),
  ('WH-WEST', 'TAPE-CLR-48', 'transfer_out', -80, 320, 'TR-2026-001', 'TR-001-OUT-2', 'Dispatched to Newark', '2026-01-11T08:05:00Z'::timestamptz),
  ('WH-EAST', 'BOLT-M8-100', 'transfer_in', 40, 1250, 'TR-2026-001', 'TR-001-IN-1', 'Received from Oakland', '2026-01-14T15:00:00Z'::timestamptz),
  ('WH-EAST', 'TAPE-CLR-48', 'transfer_in', 80, 320, 'TR-2026-001', 'TR-001-IN-2', 'Received from Oakland', '2026-01-14T15:05:00Z'::timestamptz),
  ('WH-WEST', 'BOX-MED-18', 'transfer_out', -130, 185, 'TR-2026-002', 'TR-002-OUT-1', 'Dispatched to Chicago', '2026-01-19T09:00:00Z'::timestamptz)
) AS v(warehouse_code, sku, movement_type, quantity_delta, unit_cost_cents, transfer_number, reference_code, note, created_at)
JOIN warehouses w ON w.code = v.warehouse_code
JOIN items i ON i.sku = v.sku
JOIN transfers t ON t.transfer_number = v.transfer_number;

INSERT INTO stock_movements (warehouse_id, item_id, movement_type, quantity_delta, unit_cost_cents, currency, purchase_order_id, transfer_id, reference_code, note, created_at)
SELECT w.id, i.id, v.movement_type, v.quantity_delta, v.unit_cost_cents, 'USD', NULL, NULL, v.reference_code, v.note, v.created_at
FROM (VALUES
  ('WH-EAST', 'SENS-TMP-02', 'outbound_shipment', -22, 2400, 'SHIP-9001', 'Customer fulfillment batch 9001', '2026-01-16T16:00:00Z'::timestamptz),
  ('WH-WEST', 'BOLT-M8-100', 'outbound_shipment', -50, 1250, 'SHIP-9002', 'Customer fulfillment batch 9002', '2026-01-17T13:00:00Z'::timestamptz),
  ('WH-EAST', 'CABL-USB-2M', 'adjustment', -3, 650, 'ADJ-2026-01', 'Cycle count damaged units', '2026-01-20T10:00:00Z'::timestamptz)
) AS v(warehouse_code, sku, movement_type, quantity_delta, unit_cost_cents, reference_code, note, created_at)
JOIN warehouses w ON w.code = v.warehouse_code
JOIN items i ON i.sku = v.sku;

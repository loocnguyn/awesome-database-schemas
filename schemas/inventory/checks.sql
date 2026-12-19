-- A stock movement cannot push warehouse stock below zero.
DO $$
BEGIN
  INSERT INTO stock_movements (warehouse_id, item_id, movement_type, quantity_delta, unit_cost_cents, currency, reference_code, note)
  SELECT w.id, i.id, 'outbound_shipment', -500, i.unit_cost_cents, i.currency, 'SHIP-OVERDRAW', 'Exceeds balance'
  FROM warehouses w
  JOIN items i ON i.sku = 'SENS-TMP-02'
  WHERE w.code = 'WH-EAST';
  RAISE EXCEPTION 'accepted bad data: negative stock balance';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- Stock movements cannot be updated after they are recorded.
DO $$
BEGIN
  UPDATE stock_movements
  SET quantity_delta = -1
  WHERE reference_code = 'ADJ-2026-01';
  RAISE EXCEPTION 'accepted bad data: updated ledger row';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- Stock movements cannot be deleted from the ledger.
DO $$
BEGIN
  DELETE FROM stock_movements
  WHERE reference_code = 'ADJ-2026-01';
  RAISE EXCEPTION 'accepted bad data: deleted ledger row';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A transfer cannot use the same warehouse as both source and destination.
DO $$
BEGIN
  INSERT INTO transfers (transfer_number, source_warehouse_id, destination_warehouse_id, status)
  SELECT 'TR-2026-SELF', id, id, 'requested'
  FROM warehouses
  WHERE code = 'WH-WEST';
  RAISE EXCEPTION 'accepted bad data: self-transfer';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A purchase receipt movement must have a positive quantity and a purchase order.
DO $$
BEGIN
  INSERT INTO stock_movements (warehouse_id, item_id, movement_type, quantity_delta, unit_cost_cents, currency, reference_code, note)
  SELECT w.id, i.id, 'purchase_receipt', -5, i.unit_cost_cents, i.currency, 'RCV-BAD-SIGN', 'Missing PO and negative qty'
  FROM warehouses w
  JOIN items i ON i.sku = 'BOLT-M8-100'
  WHERE w.code = 'WH-WEST';
  RAISE EXCEPTION 'accepted bad data: invalid purchase receipt movement';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- The outbound leg of a transfer item cannot be posted twice.
DO $$
BEGIN
  INSERT INTO stock_movements (warehouse_id, item_id, movement_type, quantity_delta, unit_cost_cents, currency, transfer_id, reference_code, note)
  SELECT w.id, i.id, 'transfer_out', -1, i.unit_cost_cents, i.currency, t.id, 'TR-001-OUT-DUP', 'Duplicate dispatch'
  FROM warehouses w
  JOIN items i ON i.sku = 'BOLT-M8-100'
  JOIN transfers t ON t.transfer_number = 'TR-2026-001'
  WHERE w.code = 'WH-WEST';
  RAISE EXCEPTION 'accepted bad data: duplicate transfer_out movement';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

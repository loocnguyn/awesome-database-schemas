CREATE TABLE warehouses (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code text NOT NULL UNIQUE CHECK (code ~ '^[A-Z0-9-]+$'),
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  city text NOT NULL CHECK (char_length(trim(city)) > 0),
  country_code char(2) NOT NULL CHECK (country_code ~ '^[A-Z]{2}$'),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE suppliers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code text NOT NULL UNIQUE CHECK (code ~ '^[A-Z0-9-]+$'),
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  contact_email text NOT NULL CHECK (contact_email = lower(contact_email) AND position('@' in contact_email) > 1),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  sku text NOT NULL UNIQUE CHECK (char_length(trim(sku)) > 0),
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  unit_of_measure text NOT NULL CHECK (unit_of_measure IN ('each', 'box', 'kg', 'liter')),
  reorder_point integer NOT NULL DEFAULT 0 CHECK (reorder_point >= 0),
  unit_cost_cents bigint NOT NULL CHECK (unit_cost_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE purchase_orders (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  po_number text NOT NULL UNIQUE CHECK (char_length(trim(po_number)) > 0),
  supplier_id bigint NOT NULL REFERENCES suppliers (id) ON DELETE RESTRICT,
  warehouse_id bigint NOT NULL REFERENCES warehouses (id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'ordered', 'partially_received', 'received', 'cancelled')),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  ordered_at timestamptz,
  expected_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (expected_at IS NULL OR ordered_at IS NULL OR expected_at >= ordered_at),
  CHECK (status NOT IN ('ordered', 'partially_received', 'received') OR ordered_at IS NOT NULL),
  -- Supports composite FK from purchase_order_items so every line matches the PO currency.
  UNIQUE (id, currency)
);

CREATE INDEX purchase_orders_supplier_id_idx ON purchase_orders (supplier_id);
CREATE INDEX purchase_orders_warehouse_id_status_idx ON purchase_orders (warehouse_id, status);

CREATE TABLE purchase_order_items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  purchase_order_id bigint NOT NULL,
  item_id bigint NOT NULL REFERENCES items (id) ON DELETE RESTRICT,
  ordered_qty integer NOT NULL CHECK (ordered_qty > 0),
  received_qty integer NOT NULL DEFAULT 0 CHECK (received_qty >= 0 AND received_qty <= ordered_qty),
  unit_cost_cents bigint NOT NULL CHECK (unit_cost_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  FOREIGN KEY (purchase_order_id, currency) REFERENCES purchase_orders (id, currency) ON DELETE CASCADE,
  UNIQUE (purchase_order_id, item_id)
);

CREATE INDEX purchase_order_items_item_id_idx ON purchase_order_items (item_id);

CREATE TABLE transfers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  transfer_number text NOT NULL UNIQUE CHECK (char_length(trim(transfer_number)) > 0),
  source_warehouse_id bigint NOT NULL REFERENCES warehouses (id) ON DELETE RESTRICT,
  destination_warehouse_id bigint NOT NULL REFERENCES warehouses (id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'requested' CHECK (status IN ('requested', 'in_transit', 'completed', 'cancelled')),
  shipped_at timestamptz,
  received_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (source_warehouse_id <> destination_warehouse_id),
  CHECK (received_at IS NULL OR (shipped_at IS NOT NULL AND received_at >= shipped_at)),
  CHECK (status NOT IN ('in_transit', 'completed') OR shipped_at IS NOT NULL),
  CHECK (status <> 'completed' OR received_at IS NOT NULL)
);

CREATE INDEX transfers_source_warehouse_id_idx ON transfers (source_warehouse_id);
CREATE INDEX transfers_destination_warehouse_id_status_idx ON transfers (destination_warehouse_id, status);
CREATE INDEX transfers_status_idx ON transfers (status);

CREATE TABLE transfer_items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  transfer_id bigint NOT NULL REFERENCES transfers (id) ON DELETE CASCADE,
  item_id bigint NOT NULL REFERENCES items (id) ON DELETE RESTRICT,
  quantity integer NOT NULL CHECK (quantity > 0),
  UNIQUE (transfer_id, item_id)
);

CREATE INDEX transfer_items_item_id_idx ON transfer_items (item_id);

CREATE TABLE stock_balances (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  warehouse_id bigint NOT NULL REFERENCES warehouses (id) ON DELETE RESTRICT,
  item_id bigint NOT NULL REFERENCES items (id) ON DELETE RESTRICT,
  quantity_on_hand integer NOT NULL DEFAULT 0 CHECK (quantity_on_hand >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (warehouse_id, item_id)
);

CREATE INDEX stock_balances_item_id_idx ON stock_balances (item_id);

CREATE TABLE stock_movements (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  warehouse_id bigint NOT NULL REFERENCES warehouses (id) ON DELETE RESTRICT,
  item_id bigint NOT NULL REFERENCES items (id) ON DELETE RESTRICT,
  movement_type text NOT NULL CHECK (movement_type IN ('purchase_receipt', 'transfer_out', 'transfer_in', 'outbound_shipment', 'adjustment')),
  quantity_delta integer NOT NULL CHECK (quantity_delta <> 0),
  unit_cost_cents bigint NOT NULL CHECK (unit_cost_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  purchase_order_id bigint REFERENCES purchase_orders (id) ON DELETE RESTRICT,
  transfer_id bigint REFERENCES transfers (id) ON DELETE RESTRICT,
  reference_code text NOT NULL UNIQUE CHECK (char_length(trim(reference_code)) > 0),
  note text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (movement_type <> 'purchase_receipt' OR (quantity_delta > 0 AND purchase_order_id IS NOT NULL AND transfer_id IS NULL)),
  CHECK (movement_type <> 'transfer_out' OR (quantity_delta < 0 AND transfer_id IS NOT NULL AND purchase_order_id IS NULL)),
  CHECK (movement_type <> 'transfer_in' OR (quantity_delta > 0 AND transfer_id IS NOT NULL AND purchase_order_id IS NULL)),
  CHECK (movement_type <> 'outbound_shipment' OR (quantity_delta < 0 AND purchase_order_id IS NULL AND transfer_id IS NULL)),
  CHECK (movement_type <> 'adjustment' OR (purchase_order_id IS NULL AND transfer_id IS NULL))
);

CREATE INDEX stock_movements_warehouse_id_item_id_created_at_idx
  ON stock_movements (warehouse_id, item_id, created_at DESC);
CREATE INDEX stock_movements_item_id_idx ON stock_movements (item_id);
CREATE INDEX stock_movements_purchase_order_id_idx ON stock_movements (purchase_order_id);
CREATE INDEX stock_movements_transfer_id_idx ON stock_movements (transfer_id);
-- Prevent posting the outbound or inbound leg of a transfer item more than once.
CREATE UNIQUE INDEX stock_movements_one_transfer_out
  ON stock_movements (transfer_id, item_id) WHERE movement_type = 'transfer_out';
CREATE UNIQUE INDEX stock_movements_one_transfer_in
  ON stock_movements (transfer_id, item_id) WHERE movement_type = 'transfer_in';

-- Keep stock_balances synchronized and reject any movement that pushes stock below zero.
CREATE FUNCTION apply_stock_movement() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO stock_balances (warehouse_id, item_id, quantity_on_hand, updated_at)
  VALUES (NEW.warehouse_id, NEW.item_id, 0, NEW.created_at)
  ON CONFLICT (warehouse_id, item_id) DO NOTHING;

  UPDATE stock_balances
  SET quantity_on_hand = quantity_on_hand + NEW.quantity_delta,
      updated_at = GREATEST(updated_at, NEW.created_at)
  WHERE warehouse_id = NEW.warehouse_id
    AND item_id = NEW.item_id;

  RETURN NEW;
END;
$$;

CREATE TRIGGER stock_movements_apply_balance
  AFTER INSERT ON stock_movements
  FOR EACH ROW
  EXECUTE FUNCTION apply_stock_movement();

-- Ledger rows are immutable; corrections must be recorded as a new adjustment movement.
CREATE FUNCTION prevent_stock_movement_mutation() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION 'stock_movements is append-only; insert a reversing movement instead'
    USING ERRCODE = 'check_violation';
END;
$$;

CREATE TRIGGER stock_movements_append_only
  BEFORE UPDATE OR DELETE OR TRUNCATE ON stock_movements
  FOR EACH STATEMENT
  EXECUTE FUNCTION prevent_stock_movement_mutation();

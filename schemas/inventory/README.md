# Inventory

Multi-warehouse inventory systems that track stock through an append-only ledger, supplier purchase orders, and inter-warehouse transfers.

## Diagram

```mermaid
erDiagram
  suppliers ||--o{ purchase_orders : supplies
  warehouses ||--o{ purchase_orders : receives
  purchase_orders ||--o{ purchase_order_items : contains
  items ||--o{ purchase_order_items : ordered_in
  warehouses ||--o{ transfers : ships_from
  warehouses ||--o{ transfers : ships_to
  transfers ||--o{ transfer_items : moves
  items ||--o{ transfer_items : transferred_in
  warehouses ||--o{ stock_balances : stores
  items ||--o{ stock_balances : stocked_as
  warehouses ||--o{ stock_movements : logs
  items ||--o{ stock_movements : tracks
  purchase_orders ||--o{ stock_movements : triggers
  transfers ||--o{ stock_movements : triggers

  warehouses {
    bigint id PK
    text code UK
    text name
    text city
    boolean is_active
  }

  suppliers {
    bigint id PK
    text code UK
    text name
    text contact_email
  }

  items {
    bigint id PK
    text sku UK
    text name
    integer reorder_point
    bigint unit_cost_cents
  }

  purchase_orders {
    bigint id PK
    text po_number UK
    bigint supplier_id FK
    bigint warehouse_id FK
    text status
    timestamptz expected_at
  }

  purchase_order_items {
    bigint id PK
    bigint purchase_order_id FK
    bigint item_id FK
    integer ordered_qty
    integer received_qty
    bigint unit_cost_cents
  }

  transfers {
    bigint id PK
    text transfer_number UK
    bigint source_warehouse_id FK
    bigint destination_warehouse_id FK
    text status
    timestamptz shipped_at
  }

  transfer_items {
    bigint id PK
    bigint transfer_id FK
    bigint item_id FK
    integer quantity
  }

  stock_balances {
    bigint id PK
    bigint warehouse_id FK
    bigint item_id FK
    integer quantity_on_hand
    timestamptz updated_at
  }

  stock_movements {
    bigint id PK
    bigint warehouse_id FK
    bigint item_id FK
    text movement_type
    integer quantity_delta
    text reference_code UK
  }
```

## Rules the database keeps

- Warehouse codes, supplier codes, item SKUs, purchase order numbers, transfer numbers, and movement reference codes are all unique.
- Stock balances never go below zero; an `AFTER INSERT` trigger applies every ledger row to `stock_balances`, rolling back any movement that would overdraw a warehouse.
- `stock_movements` is strictly append-only; a `BEFORE UPDATE OR DELETE` trigger blocks edits and deletions so corrections must be posted as new adjustment rows.
- Every movement row has a non-zero `quantity_delta` whose sign and document reference match its `movement_type` (for example, `purchase_receipt` must be positive with a `purchase_order_id`, and `transfer_out` must be negative with a `transfer_id`).
- Partial unique indexes stop the `transfer_out` or `transfer_in` leg of the same `(transfer_id, item_id)` from being posted twice.
- Purchase order items must match their parent purchase order currency and cannot record `received_qty` higher than `ordered_qty`.
- Transfers cannot ship from a warehouse to itself, and `received_at` cannot be earlier than `shipped_at`.

## Design decisions

- **Append-only `stock_movements` paired with `stock_balances`**: Summing the full ledger on every checkout is slow, while updating a mutable count alone loses audit history. Maintaining `stock_balances` inside an insert trigger gives fast reads, row-level locking against race conditions, and an immutable audit trail. Drop the trigger only if your workload writes thousands of movements per second for the same hot SKU and needs batched aggregation instead.
- **Two movements per transfer (`transfer_out` and `transfer_in`)**: Recording dispatch and receipt as separate ledger events lets stock show as in transit while on a truck instead of teleporting between warehouses. Use a single atomic swap only if transfers happen within the same building in real time.
- **Trigger-enforced immutability instead of permissions alone**: Role permissions (`REVOKE UPDATE, DELETE`) are easy to bypass by a superuser or migration script. A statement-level trigger enforces the rule for every caller, including the application role during tests.
- **Warehouse-level stock instead of bin-level stock**: Tracking balances per `(warehouse_id, item_id)` keeps the model small and clear for most businesses. Add a `bins` or `locations` table and replace `warehouse_id` with `bin_id` when pickers need exact aisle and shelf counts.
- **Cost snapshot on `stock_movements`**: Storing `unit_cost_cents` on each movement preserves the cost at the time of receipt or shipment even when `items.unit_cost_cents` changes later. Add a separate lot table if you need strict FIFO or expiry-date tracking.

## When it grows

- **Add stock reservations**: When multiple sales channels promise the same warehouse stock at the same time, add a `stock_reservations` table and track `quantity_reserved` alongside `quantity_on_hand` so available stock equals `quantity_on_hand - quantity_reserved`.
- **Add lot and expiry tracking**: When selling food, medicine, or serialized electronics, add a `lots` table (batch number and expiry date) and key `stock_balances` and `stock_movements` by `(warehouse_id, item_id, lot_id)`.
- **Partition `stock_movements` by `created_at`**: When the ledger reaches tens of millions of rows and historical audits slow down vacuums or backups, range-partition `stock_movements` by month while keeping `stock_balances` small.

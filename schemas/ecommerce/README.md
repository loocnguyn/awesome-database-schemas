# Ecommerce

Online stores selling physical products with size or color variants, shopping carts, order history, payments, shipments, and verified buyer reviews.

## Diagram

```mermaid
erDiagram
  customers ||--o{ addresses : owns
  customers ||--o{ carts : has
  customers ||--o{ orders : places
  customers ||--o{ reviews : writes
  categories ||--o{ categories : parents
  categories ||--o{ products : groups
  products ||--o{ product_variants : has
  products ||--o{ order_items : referenced_by
  products ||--o{ reviews : receives
  carts ||--o{ cart_items : contains
  product_variants ||--o{ cart_items : added_to
  product_variants ||--o{ order_items : purchased_as
  addresses ||--o{ orders : receives
  orders ||--o{ order_items : contains
  orders ||--o{ payments : paid_by
  orders ||--o{ shipments : fulfilled_by
  orders ||--o{ reviews : verifies
  order_items ||--o{ reviews : backs

  customers {
    bigint id PK
    text email UK
    text full_name
    timestamptz created_at
  }

  addresses {
    bigint id PK
    bigint customer_id FK
    text label
    text city
    char country_code
    boolean is_default
  }

  categories {
    bigint id PK
    bigint parent_id FK
    text slug UK
    text name
  }

  products {
    bigint id PK
    bigint category_id FK
    text slug UK
    text name
    text status
  }

  product_variants {
    bigint id PK
    bigint product_id FK
    text sku UK
    bigint price_cents
    char currency
    integer stock_quantity
  }

  carts {
    bigint id PK
    bigint customer_id FK
    text status
    char currency
    timestamptz updated_at
  }

  cart_items {
    bigint id PK
    bigint cart_id FK
    bigint product_variant_id FK
    integer quantity
  }

  orders {
    bigint id PK
    text order_number UK
    bigint customer_id FK
    bigint shipping_address_id FK
    text status
    bigint total_cents
  }

  order_items {
    bigint id PK
    bigint order_id FK
    bigint product_id FK
    bigint product_variant_id FK
    integer quantity
    bigint unit_price_cents
  }

  payments {
    bigint id PK
    bigint order_id FK
    text provider_ref UK
    bigint amount_cents
    text status
    timestamptz captured_at
  }

  shipments {
    bigint id PK
    bigint order_id FK
    text carrier
    text tracking_number
    text status
    timestamptz delivered_at
  }

  reviews {
    bigint id PK
    bigint product_id FK
    bigint customer_id FK
    bigint order_id FK
    bigint order_item_id FK
    smallint rating
  }
```

## Rules the database keeps

- Customer emails are unique, stored in lowercase, and contain `@`.
- Each customer can have at most one default shipping address and at most one open cart.
- A category cannot be its own parent.
- Product variants have unique SKUs, non-negative prices, valid three-letter uppercase currencies, and stock that never drops below zero.
- Cart items and order items require positive quantities and allow each variant only once per cart or order.
- An order can only ship to an address owned by the same customer, and `total_cents` always equals `subtotal_cents + shipping_cents`.
- Order items and payments must share the same currency as their parent order, and `line_total_cents` always equals `unit_price_cents * quantity`.
- Each order can have at most one captured payment, and `captured_at` is present if and only if the payment is captured or refunded.
- Shipments have unique `(carrier, tracking_number)` pairs, cannot be delivered before they are shipped, and require timestamps for in-transit and delivered states.
- Reviews require a 1 to 5 rating, allow only one review per customer and product, and use composite foreign keys to prove the customer ordered that exact product.

## Design decisions

- **Price and title snapshots on `order_items`**: `order_items` copies `sku_snapshot`, `title_snapshot`, and `unit_price_cents` from `product_variants` at checkout so later catalog edits never rewrite past receipts. Choose a separate price history table only if you also need to query historical catalog prices for items nobody bought.
- **Composite foreign keys for buyer-only reviews**: `reviews` references `(order_id, customer_id)` on `orders` and `(order_item_id, order_id, product_id)` on `order_items`. This proves the reviewer bought the product without triggers, though it does not block a review on a cancelled order; add a trigger if you must restrict reviews strictly to delivered orders.
- **Partial unique indexes for active states**: `carts_one_open_per_customer`, `addresses_one_default_per_customer`, and `payments_one_captured_per_order` enforce single-active rules while keeping history rows in the same tables. Choose a separate table only if active and historical rows have completely different columns.
- **Single `stock_quantity` column on `product_variants`**: Keeping stock on the variant keeps checkout simple (`UPDATE ... SET stock_quantity = stock_quantity - qty`). Move to a warehouse and movement ledger schema when you ship from multiple locations or need an audit trail of every stock change.
- **Address reference on `orders`**: `orders` points to `addresses` with `ON DELETE RESTRICT` so addresses used by past orders stay intact. Snapshot the address text onto `orders` if customers need to edit an address in place without changing historical shipping labels.

## When it grows

- **Separate inventory reservations and warehouses**: When overselling during flash sales or shipping from multiple warehouses becomes common, split stock out of `product_variants` into per-warehouse balances and short-lived checkout holds.
- **Add taxes, discounts, and partial refunds**: When promotions, sales tax lines, or multi-item partial refunds appear, add `order_adjustments` and `refunds` tables instead of folding those numbers into `subtotal_cents` or overwriting `payments.status`.
- **Partition `orders`, `order_items`, and `payments` by time**: When order tables grow into tens of millions of rows and monthly reporting or archiving slows down, range-partition them by `placed_at` or `created_at`.

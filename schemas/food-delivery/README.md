# Food Delivery

Local food delivery marketplaces connecting customers, restaurants with opening hours and customizable menus, couriers, order status tracking, and ratings.

## Diagram

```mermaid
erDiagram
  restaurants ||--o{ restaurant_hours : opens_during
  restaurants ||--o{ menu_items : offers
  restaurants ||--o{ orders : fulfills
  restaurants ||--o{ order_items : prepares
  restaurants ||--o{ ratings : receives
  menu_items ||--o{ menu_item_options : customizes_with
  menu_items ||--o{ order_items : ordered_as
  menu_items ||--o{ order_item_options : scopes
  menu_item_options ||--o{ order_item_options : selected_in
  customers ||--o{ orders : places
  customers ||--o{ ratings : writes
  couriers ||--o{ orders : delivers
  couriers ||--o{ ratings : receives
  orders ||--o{ order_items : contains
  orders ||--o{ order_status_events : logs
  orders ||--o| ratings : rated_by
  order_items ||--o{ order_item_options : includes

  customers {
    bigint id PK
    text email UK
    text full_name
    text phone
  }

  restaurants {
    bigint id PK
    text slug UK
    text name
    text cuisine
    bigint delivery_fee_cents
    char currency
  }

  restaurant_hours {
    bigint id PK
    bigint restaurant_id FK
    smallint day_of_week
    int4range open_minutes
  }

  menu_items {
    bigint id PK
    bigint restaurant_id FK
    text name
    text category
    bigint price_cents
    boolean is_available
  }

  menu_item_options {
    bigint id PK
    bigint menu_item_id FK
    text group_name
    text option_name
    bigint price_delta_cents
  }

  couriers {
    bigint id PK
    text email UK
    text full_name
    text vehicle_type
    text status
  }

  orders {
    bigint id PK
    text order_number UK
    bigint customer_id FK
    bigint restaurant_id FK
    bigint courier_id FK
    text status
  }

  order_items {
    bigint id PK
    bigint order_id FK
    bigint restaurant_id FK
    bigint menu_item_id FK
    integer quantity
    bigint unit_price_cents
  }

  order_item_options {
    bigint id PK
    bigint order_item_id FK
    bigint menu_item_id FK
    bigint menu_item_option_id FK
    bigint price_delta_cents
  }

  order_status_events {
    bigint id PK
    bigint order_id FK
    text status
    text changed_by
    timestamptz changed_at
  }

  ratings {
    bigint id PK
    bigint order_id FK
    bigint customer_id FK
    bigint restaurant_id FK
    bigint courier_id FK
    smallint restaurant_rating
  }
```

## Rules the database keeps

- Restaurant opening windows use `int4range` minutes from midnight (`0` to `1440`), must be non-empty and bounded, and an `EXCLUDE USING gist` constraint prevents overlapping hours for the same restaurant on the same day.
- Menu items, options, and orders must match their restaurant's three-letter uppercase currency.
- Composite foreign keys guarantee every `order_items` row belongs to the order's restaurant, and every `order_item_options` row belongs to that dish's `menu_item_id`.
- An order cannot be `picked_up` or `delivered` without a `courier_id`, `delivered_at` is present if and only if `status = 'delivered'`, and `total_cents` always equals `subtotal_cents + delivery_fee_cents + tip_cents`.
- A partial unique index limits each courier to at most one active `picked_up` order at a time.
- `order_status_events` records each lifecycle status at most once per order.
- Each order can be rated at most once, ratings must be between 1 and 5, `courier_id` and `courier_rating` must either both be set or both be null, and composite foreign keys verify the customer, restaurant, and courier match the order.

## Design decisions

- **`int4range` minutes with `btree_gist` for `restaurant_hours`**: Storing half-open minute ranges like `[690, 870)` supports split lunch and dinner shifts while letting PostgreSQL reject overlaps in one constraint. Add a holiday exceptions table if restaurants often override regular weekly hours for special dates.
- **No unique constraint on `(order_id, menu_item_id)` in `order_items`**: A single customer often orders two of the same dish with different customizations (for example, one spicy ramen and one mild ramen). Each customized line therefore gets its own `order_items` row linked to `order_item_options`.
- **Both `orders.status` and `order_status_events`**: Keeping the current status on `orders` makes dispatch filtering fast and enables partial unique indexes, while `order_status_events` keeps the full timestamped audit trail. Update both inside one database transaction in the application.
- **Single-order pickup constraint on `orders`**: `orders_one_active_pickup_per_courier` models simple one-order-at-a-time dispatch cleanly. Drop that partial unique index and introduce a `delivery_batches` table when couriers begin stacking nearby orders.
- **Price and name snapshots on `order_items` and `order_item_options`**: Menus and topping prices change frequently, so snapshots preserve exact customer receipts without keeping old menu versions online.

## When it grows

- **Add spatial indexing with PostGIS**: When dispatch needs radius search and nearest-courier matching across thousands of restaurants and couriers, add `geography(Point, 4326)` columns and GiST spatial indexes instead of filtering by `city`.
- **Add courier shift and batch tables**: When couriers carry multiple stacked orders or work scheduled zones, add `delivery_batches` and `courier_shifts` (also with `EXCLUDE USING gist` on `tstzrange`).
- **Move high-frequency courier GPS pings out of the relational core**: When live map tracking sends location updates every few seconds, keep latest courier coordinates in an in-memory store or separate time-series table instead of updating `couriers` on every ping.

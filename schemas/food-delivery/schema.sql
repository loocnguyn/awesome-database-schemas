CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE customers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email text NOT NULL UNIQUE CHECK (email = lower(email) AND position('@' in email) > 1),
  full_name text NOT NULL CHECK (char_length(trim(full_name)) > 0),
  phone text NOT NULL CHECK (char_length(trim(phone)) > 0),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE restaurants (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  slug text NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  cuisine text NOT NULL CHECK (char_length(trim(cuisine)) > 0),
  city text NOT NULL CHECK (char_length(trim(city)) > 0),
  timezone text NOT NULL CHECK (char_length(trim(timezone)) > 0),
  delivery_fee_cents bigint NOT NULL DEFAULT 0 CHECK (delivery_fee_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  -- Supports composite FKs so menu items and orders match the restaurant currency.
  UNIQUE (id, currency)
);

CREATE TABLE restaurant_hours (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  restaurant_id bigint NOT NULL REFERENCES restaurants (id) ON DELETE CASCADE,
  day_of_week smallint NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
  -- Minutes since local midnight as a half-open [start, end) range inside [0, 1440].
  open_minutes int4range NOT NULL,
  CHECK (
    NOT isempty(open_minutes)
    AND NOT lower_inf(open_minutes)
    AND NOT upper_inf(open_minutes)
    AND lower(open_minutes) >= 0
    AND upper(open_minutes) <= 1440
  ),
  -- Prevents overlapping opening windows for the same restaurant on the same weekday.
  EXCLUDE USING gist (
    restaurant_id WITH =,
    day_of_week WITH =,
    open_minutes WITH &&
  )
);

CREATE TABLE menu_items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  restaurant_id bigint NOT NULL,
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  category text NOT NULL CHECK (char_length(trim(category)) > 0),
  price_cents bigint NOT NULL CHECK (price_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  is_available boolean NOT NULL DEFAULT true,
  FOREIGN KEY (restaurant_id, currency) REFERENCES restaurants (id, currency) ON DELETE CASCADE,
  UNIQUE (restaurant_id, name),
  -- Supports composite FK from order_items so an order only contains that restaurant's dishes.
  UNIQUE (id, restaurant_id),
  UNIQUE (id, currency)
);

CREATE TABLE menu_item_options (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  menu_item_id bigint NOT NULL,
  group_name text NOT NULL CHECK (char_length(trim(group_name)) > 0),
  option_name text NOT NULL CHECK (char_length(trim(option_name)) > 0),
  price_delta_cents bigint NOT NULL DEFAULT 0 CHECK (price_delta_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  is_available boolean NOT NULL DEFAULT true,
  FOREIGN KEY (menu_item_id, currency) REFERENCES menu_items (id, currency) ON DELETE CASCADE,
  UNIQUE (menu_item_id, group_name, option_name),
  -- Supports composite FK from order_item_options so chosen options belong to the item.
  UNIQUE (id, menu_item_id)
);

CREATE TABLE couriers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email text NOT NULL UNIQUE CHECK (email = lower(email) AND position('@' in email) > 1),
  full_name text NOT NULL CHECK (char_length(trim(full_name)) > 0),
  vehicle_type text NOT NULL CHECK (vehicle_type IN ('bike', 'scooter', 'car')),
  status text NOT NULL DEFAULT 'offline' CHECK (status IN ('offline', 'available', 'delivering')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE orders (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_number text NOT NULL UNIQUE CHECK (char_length(trim(order_number)) > 0),
  customer_id bigint NOT NULL REFERENCES customers (id) ON DELETE RESTRICT,
  restaurant_id bigint NOT NULL,
  courier_id bigint REFERENCES couriers (id) ON DELETE RESTRICT,
  delivery_address text NOT NULL CHECK (char_length(trim(delivery_address)) > 0),
  status text NOT NULL DEFAULT 'placed' CHECK (status IN ('placed', 'accepted', 'preparing', 'picked_up', 'delivered', 'cancelled')),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  subtotal_cents bigint NOT NULL CHECK (subtotal_cents >= 0),
  delivery_fee_cents bigint NOT NULL DEFAULT 0 CHECK (delivery_fee_cents >= 0),
  tip_cents bigint NOT NULL DEFAULT 0 CHECK (tip_cents >= 0),
  total_cents bigint NOT NULL CHECK (total_cents = subtotal_cents + delivery_fee_cents + tip_cents),
  placed_at timestamptz NOT NULL DEFAULT now(),
  delivered_at timestamptz,
  FOREIGN KEY (restaurant_id, currency) REFERENCES restaurants (id, currency) ON DELETE RESTRICT,
  CHECK (status NOT IN ('picked_up', 'delivered') OR courier_id IS NOT NULL),
  CHECK ((status = 'delivered') = (delivered_at IS NOT NULL)),
  CHECK (delivered_at IS NULL OR delivered_at >= placed_at),
  -- Supports composite FKs from order_items and ratings.
  UNIQUE (id, restaurant_id),
  UNIQUE (id, customer_id, restaurant_id),
  UNIQUE (id, courier_id)
);

CREATE INDEX orders_customer_id_placed_at_idx ON orders (customer_id, placed_at DESC);
CREATE INDEX orders_restaurant_id_status_idx ON orders (restaurant_id, status);
CREATE INDEX orders_courier_id_idx ON orders (courier_id);
CREATE INDEX orders_status_placed_at_idx ON orders (status, placed_at);
-- Single-order dispatch: a courier can carry at most one picked_up order at a time.
CREATE UNIQUE INDEX orders_one_active_pickup_per_courier ON orders (courier_id) WHERE status = 'picked_up';

CREATE TABLE order_items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id bigint NOT NULL,
  restaurant_id bigint NOT NULL REFERENCES restaurants (id) ON DELETE RESTRICT,
  menu_item_id bigint NOT NULL,
  item_name_snapshot text NOT NULL CHECK (char_length(trim(item_name_snapshot)) > 0),
  quantity integer NOT NULL CHECK (quantity > 0),
  unit_price_cents bigint NOT NULL CHECK (unit_price_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  FOREIGN KEY (order_id, restaurant_id) REFERENCES orders (id, restaurant_id) ON DELETE CASCADE,
  FOREIGN KEY (menu_item_id, restaurant_id) REFERENCES menu_items (id, restaurant_id) ON DELETE RESTRICT,
  -- Supports composite FK from order_item_options so options belong to this dish.
  UNIQUE (id, menu_item_id)
);

CREATE INDEX order_items_order_id_idx ON order_items (order_id);
CREATE INDEX order_items_restaurant_id_idx ON order_items (restaurant_id);
CREATE INDEX order_items_menu_item_id_idx ON order_items (menu_item_id);

CREATE TABLE order_item_options (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_item_id bigint NOT NULL,
  menu_item_id bigint NOT NULL REFERENCES menu_items (id) ON DELETE RESTRICT,
  menu_item_option_id bigint NOT NULL,
  option_name_snapshot text NOT NULL CHECK (char_length(trim(option_name_snapshot)) > 0),
  price_delta_cents bigint NOT NULL DEFAULT 0 CHECK (price_delta_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  FOREIGN KEY (order_item_id, menu_item_id) REFERENCES order_items (id, menu_item_id) ON DELETE CASCADE,
  FOREIGN KEY (menu_item_option_id, menu_item_id) REFERENCES menu_item_options (id, menu_item_id) ON DELETE RESTRICT,
  UNIQUE (order_item_id, menu_item_option_id)
);

CREATE INDEX order_item_options_menu_item_id_idx ON order_item_options (menu_item_id);
CREATE INDEX order_item_options_menu_item_option_id_idx ON order_item_options (menu_item_option_id);

CREATE TABLE order_status_events (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id bigint NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  status text NOT NULL CHECK (status IN ('placed', 'accepted', 'preparing', 'picked_up', 'delivered', 'cancelled')),
  changed_by text NOT NULL CHECK (changed_by IN ('customer', 'restaurant', 'courier', 'system')),
  note text NOT NULL DEFAULT '',
  changed_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (order_id, status)
);

CREATE TABLE ratings (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id bigint NOT NULL UNIQUE,
  customer_id bigint NOT NULL REFERENCES customers (id) ON DELETE RESTRICT,
  restaurant_id bigint NOT NULL REFERENCES restaurants (id) ON DELETE RESTRICT,
  courier_id bigint REFERENCES couriers (id) ON DELETE RESTRICT,
  restaurant_rating smallint NOT NULL CHECK (restaurant_rating BETWEEN 1 AND 5),
  courier_rating smallint CHECK (courier_rating BETWEEN 1 AND 5),
  comment text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((courier_id IS NOT NULL) = (courier_rating IS NOT NULL)),
  -- Guarantees the customer, restaurant, and courier match the rated order.
  FOREIGN KEY (order_id, customer_id, restaurant_id) REFERENCES orders (id, customer_id, restaurant_id) ON DELETE RESTRICT,
  FOREIGN KEY (order_id, courier_id) REFERENCES orders (id, courier_id) ON DELETE RESTRICT
);

CREATE INDEX ratings_customer_id_idx ON ratings (customer_id);
CREATE INDEX ratings_restaurant_id_created_at_idx ON ratings (restaurant_id, created_at DESC);
CREATE INDEX ratings_courier_id_idx ON ratings (courier_id);

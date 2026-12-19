CREATE TABLE customers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email text NOT NULL UNIQUE CHECK (email = lower(email) AND position('@' in email) > 1),
  full_name text NOT NULL CHECK (char_length(trim(full_name)) > 0),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE addresses (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  customer_id bigint NOT NULL REFERENCES customers (id) ON DELETE CASCADE,
  label text NOT NULL CHECK (char_length(trim(label)) > 0),
  recipient_name text NOT NULL CHECK (char_length(trim(recipient_name)) > 0),
  line1 text NOT NULL CHECK (char_length(trim(line1)) > 0),
  line2 text,
  city text NOT NULL CHECK (char_length(trim(city)) > 0),
  postal_code text NOT NULL CHECK (char_length(trim(postal_code)) > 0),
  country_code char(2) NOT NULL CHECK (country_code ~ '^[A-Z]{2}$'),
  is_default boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  -- Supports composite FK from orders so an order only ships to its owner's address.
  UNIQUE (id, customer_id)
);

CREATE INDEX addresses_customer_id_idx ON addresses (customer_id);
CREATE UNIQUE INDEX addresses_one_default_per_customer ON addresses (customer_id) WHERE is_default;

CREATE TABLE categories (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  parent_id bigint REFERENCES categories (id) ON DELETE RESTRICT,
  slug text NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  CHECK (parent_id IS DISTINCT FROM id)
);

CREATE INDEX categories_parent_id_idx ON categories (parent_id);

CREATE TABLE products (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  category_id bigint NOT NULL REFERENCES categories (id) ON DELETE RESTRICT,
  slug text NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text NOT NULL CHECK (char_length(trim(name)) > 0),
  description text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX products_category_id_status_idx ON products (category_id, status);

CREATE TABLE product_variants (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  product_id bigint NOT NULL REFERENCES products (id) ON DELETE RESTRICT,
  sku text NOT NULL UNIQUE CHECK (char_length(trim(sku)) > 0),
  title text NOT NULL CHECK (char_length(trim(title)) > 0),
  price_cents bigint NOT NULL CHECK (price_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  stock_quantity integer NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  -- Supports composite FK from order_items so product_id always matches the chosen variant.
  UNIQUE (id, product_id)
);

CREATE INDEX product_variants_product_id_idx ON product_variants (product_id);

CREATE TABLE carts (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  customer_id bigint NOT NULL REFERENCES customers (id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'checked_out', 'abandoned')),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX carts_customer_id_idx ON carts (customer_id);
-- Each customer may have historical carts, but at most one open cart at a time.
CREATE UNIQUE INDEX carts_one_open_per_customer ON carts (customer_id) WHERE status = 'open';

CREATE TABLE cart_items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  cart_id bigint NOT NULL REFERENCES carts (id) ON DELETE CASCADE,
  product_variant_id bigint NOT NULL REFERENCES product_variants (id) ON DELETE RESTRICT,
  quantity integer NOT NULL CHECK (quantity > 0),
  added_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (cart_id, product_variant_id)
);

CREATE INDEX cart_items_product_variant_id_idx ON cart_items (product_variant_id);

CREATE TABLE orders (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_number text NOT NULL UNIQUE CHECK (char_length(trim(order_number)) > 0),
  customer_id bigint NOT NULL REFERENCES customers (id) ON DELETE RESTRICT,
  shipping_address_id bigint NOT NULL,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'shipped', 'delivered', 'cancelled')),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  subtotal_cents bigint NOT NULL CHECK (subtotal_cents >= 0),
  shipping_cents bigint NOT NULL DEFAULT 0 CHECK (shipping_cents >= 0),
  total_cents bigint NOT NULL CHECK (total_cents = subtotal_cents + shipping_cents),
  placed_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (shipping_address_id, customer_id) REFERENCES addresses (id, customer_id) ON DELETE RESTRICT,
  -- Supports composite FK from reviews to prove the reviewer owns the order.
  UNIQUE (id, customer_id),
  -- Supports composite FKs from order_items and payments to prevent mixed currencies.
  UNIQUE (id, currency)
);

CREATE INDEX orders_customer_id_placed_at_idx ON orders (customer_id, placed_at DESC);
CREATE INDEX orders_shipping_address_id_idx ON orders (shipping_address_id);
CREATE INDEX orders_status_placed_at_idx ON orders (status, placed_at);

CREATE TABLE order_items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id bigint NOT NULL,
  product_id bigint NOT NULL REFERENCES products (id) ON DELETE RESTRICT,
  product_variant_id bigint NOT NULL,
  -- Snapshots preserve catalog details and price even if the variant changes later.
  sku_snapshot text NOT NULL CHECK (char_length(trim(sku_snapshot)) > 0),
  title_snapshot text NOT NULL CHECK (char_length(trim(title_snapshot)) > 0),
  quantity integer NOT NULL CHECK (quantity > 0),
  unit_price_cents bigint NOT NULL CHECK (unit_price_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  line_total_cents bigint NOT NULL CHECK (line_total_cents = unit_price_cents * quantity),
  FOREIGN KEY (order_id, currency) REFERENCES orders (id, currency) ON DELETE CASCADE,
  FOREIGN KEY (product_variant_id, product_id) REFERENCES product_variants (id, product_id) ON DELETE RESTRICT,
  UNIQUE (order_id, product_variant_id),
  -- Supports composite FK from reviews to prove the product was part of that order.
  UNIQUE (id, order_id, product_id)
);

CREATE INDEX order_items_product_id_idx ON order_items (product_id);
CREATE INDEX order_items_product_variant_id_idx ON order_items (product_variant_id);

CREATE TABLE payments (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id bigint NOT NULL,
  provider text NOT NULL CHECK (provider IN ('stripe', 'paypal', 'bank_transfer')),
  provider_ref text NOT NULL UNIQUE CHECK (char_length(trim(provider_ref)) > 0),
  amount_cents bigint NOT NULL CHECK (amount_cents > 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  status text NOT NULL CHECK (status IN ('pending', 'authorized', 'captured', 'failed', 'refunded')),
  created_at timestamptz NOT NULL DEFAULT now(),
  captured_at timestamptz,
  FOREIGN KEY (order_id, currency) REFERENCES orders (id, currency) ON DELETE RESTRICT,
  CHECK ((status IN ('captured', 'refunded')) = (captured_at IS NOT NULL))
);

CREATE INDEX payments_order_id_idx ON payments (order_id);
-- Allows failed retries while preventing two captured charges on the same order.
CREATE UNIQUE INDEX payments_one_captured_per_order ON payments (order_id) WHERE status = 'captured';

CREATE TABLE shipments (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id bigint NOT NULL REFERENCES orders (id) ON DELETE RESTRICT,
  carrier text NOT NULL CHECK (char_length(trim(carrier)) > 0),
  tracking_number text NOT NULL CHECK (char_length(trim(tracking_number)) > 0),
  status text NOT NULL CHECK (status IN ('label_created', 'in_transit', 'delivered', 'returned')),
  shipped_at timestamptz,
  delivered_at timestamptz,
  UNIQUE (carrier, tracking_number),
  CHECK (delivered_at IS NULL OR (shipped_at IS NOT NULL AND delivered_at >= shipped_at)),
  CHECK (status <> 'delivered' OR delivered_at IS NOT NULL),
  CHECK (status NOT IN ('in_transit', 'delivered') OR shipped_at IS NOT NULL)
);

CREATE INDEX shipments_order_id_idx ON shipments (order_id);

CREATE TABLE reviews (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  product_id bigint NOT NULL REFERENCES products (id) ON DELETE RESTRICT,
  customer_id bigint NOT NULL REFERENCES customers (id) ON DELETE RESTRICT,
  order_id bigint NOT NULL,
  order_item_id bigint NOT NULL,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  title text NOT NULL CHECK (char_length(trim(title)) > 0),
  body text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (customer_id, product_id),
  -- Together these two FKs guarantee the reviewer actually ordered this product.
  FOREIGN KEY (order_id, customer_id) REFERENCES orders (id, customer_id) ON DELETE RESTRICT,
  FOREIGN KEY (order_item_id, order_id, product_id) REFERENCES order_items (id, order_id, product_id) ON DELETE RESTRICT
);

CREATE INDEX reviews_product_id_created_at_idx ON reviews (product_id, created_at DESC);
CREATE INDEX reviews_order_id_idx ON reviews (order_id);
CREATE INDEX reviews_order_item_id_idx ON reviews (order_item_id);

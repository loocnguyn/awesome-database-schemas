CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE properties (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code text NOT NULL UNIQUE CHECK (code ~ '^[A-Z0-9-]+$'),
  name text NOT NULL,
  timezone text NOT NULL,
  check_in_time time NOT NULL DEFAULT '15:00',
  check_out_time time NOT NULL DEFAULT '11:00',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE room_types (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  property_id bigint NOT NULL REFERENCES properties(id) ON DELETE RESTRICT,
  code text NOT NULL CHECK (code ~ '^[A-Z0-9_-]+$'),
  name text NOT NULL,
  max_guests smallint NOT NULL CHECK (max_guests > 0 AND max_guests <= 12),
  base_rate_cents bigint NOT NULL CHECK (base_rate_cents > 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  UNIQUE (property_id, code),
  -- Supports the composite foreign key on rooms so a room always matches its property's room type.
  UNIQUE (property_id, id)
);

CREATE TABLE rooms (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  property_id bigint NOT NULL REFERENCES properties(id) ON DELETE RESTRICT,
  room_type_id bigint NOT NULL REFERENCES room_types(id) ON DELETE RESTRICT,
  room_number text NOT NULL,
  floor smallint NOT NULL CHECK (floor >= 0),
  housekeeping_status text NOT NULL DEFAULT 'clean' CHECK (housekeeping_status IN ('clean', 'dirty', 'inspecting', 'out_of_order')),
  UNIQUE (property_id, room_number),
  FOREIGN KEY (property_id, room_type_id) REFERENCES room_types (property_id, id) ON DELETE RESTRICT
);

CREATE INDEX rooms_room_type_id_idx ON rooms (room_type_id);

CREATE TABLE nightly_rates (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  room_type_id bigint NOT NULL REFERENCES room_types(id) ON DELETE CASCADE,
  stay_date date NOT NULL,
  rate_cents bigint NOT NULL CHECK (rate_cents > 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  UNIQUE (room_type_id, stay_date)
);

CREATE TABLE guests (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email text NOT NULL UNIQUE CHECK (position('@' in email) > 1),
  full_name text NOT NULL,
  phone text,
  document_number text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE reservations (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  confirmation_code text NOT NULL UNIQUE CHECK (confirmation_code ~ '^RES-[A-Z0-9]{6}$'),
  room_id bigint NOT NULL REFERENCES rooms(id) ON DELETE RESTRICT,
  guest_id bigint NOT NULL REFERENCES guests(id) ON DELETE RESTRICT,
  check_in_date date NOT NULL,
  check_out_date date NOT NULL,
  guest_count smallint NOT NULL CHECK (guest_count > 0),
  status text NOT NULL DEFAULT 'confirmed' CHECK (status IN ('confirmed', 'checked_in', 'checked_out', 'cancelled', 'no_show')),
  quoted_total_cents bigint NOT NULL CHECK (quoted_total_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  cancelled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (check_out_date > check_in_date),
  CHECK ((status = 'cancelled') = (cancelled_at IS NOT NULL)),
  -- Half-open date ranges allow one guest to check out on the same day another checks in.
  CONSTRAINT reservations_no_double_booking EXCLUDE USING gist (
    room_id WITH =,
    daterange(check_in_date, check_out_date, '[)') WITH &&
  ) WHERE (status IN ('confirmed', 'checked_in'))
);

CREATE INDEX reservations_room_dates_idx ON reservations (room_id, check_in_date);
CREATE INDEX reservations_guest_id_idx ON reservations (guest_id);
CREATE INDEX reservations_check_in_status_idx ON reservations (check_in_date, status);

CREATE TABLE stays (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  reservation_id bigint NOT NULL UNIQUE REFERENCES reservations(id) ON DELETE RESTRICT,
  room_id bigint NOT NULL REFERENCES rooms(id) ON DELETE RESTRICT,
  checked_in_at timestamptz NOT NULL,
  checked_out_at timestamptz,
  keycard_count smallint NOT NULL DEFAULT 1 CHECK (keycard_count > 0 AND keycard_count <= 6),
  CHECK (checked_out_at IS NULL OR checked_out_at > checked_in_at)
);

-- A physical room can have at most one open stay at a time.
CREATE UNIQUE INDEX stays_one_active_per_room_idx ON stays (room_id) WHERE checked_out_at IS NULL;
CREATE INDEX stays_room_id_idx ON stays (room_id);

CREATE TABLE stay_guests (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  stay_id bigint NOT NULL REFERENCES stays(id) ON DELETE CASCADE,
  guest_id bigint NOT NULL REFERENCES guests(id) ON DELETE RESTRICT,
  is_primary boolean NOT NULL DEFAULT false,
  UNIQUE (stay_id, guest_id)
);

CREATE UNIQUE INDEX stay_guests_one_primary_idx ON stay_guests (stay_id) WHERE is_primary;
CREATE INDEX stay_guests_guest_id_idx ON stay_guests (guest_id);

CREATE TABLE invoices (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  invoice_number text NOT NULL UNIQUE CHECK (invoice_number ~ '^INV-[0-9]{4}-[0-9]{5}$'),
  reservation_id bigint NOT NULL REFERENCES reservations(id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'issued', 'paid', 'void')),
  subtotal_cents bigint NOT NULL CHECK (subtotal_cents >= 0),
  tax_cents bigint NOT NULL CHECK (tax_cents >= 0),
  total_cents bigint NOT NULL CHECK (total_cents = subtotal_cents + tax_cents),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  issued_at timestamptz,
  paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (status NOT IN ('issued', 'paid') OR issued_at IS NOT NULL),
  CHECK ((status = 'paid') = (paid_at IS NOT NULL))
);

-- Allow voiding and reissuing while keeping only one live invoice per reservation.
CREATE UNIQUE INDEX invoices_one_active_per_reservation_idx ON invoices (reservation_id) WHERE status <> 'void';
CREATE INDEX invoices_reservation_id_idx ON invoices (reservation_id);
CREATE INDEX invoices_status_issued_idx ON invoices (status, issued_at);

CREATE TABLE invoice_items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  invoice_id bigint NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  item_type text NOT NULL CHECK (item_type IN ('room_night', 'minibar', 'restaurant', 'parking', 'fee', 'discount')),
  description text NOT NULL,
  charge_date date NOT NULL,
  quantity integer NOT NULL CHECK (quantity > 0),
  unit_price_cents bigint NOT NULL,
  line_total_cents bigint NOT NULL CHECK (line_total_cents = quantity * unit_price_cents),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  CHECK (
    (item_type = 'discount' AND unit_price_cents < 0)
    OR (item_type <> 'discount' AND unit_price_cents >= 0)
  )
);

CREATE INDEX invoice_items_invoice_id_idx ON invoice_items (invoice_id);

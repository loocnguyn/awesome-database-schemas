CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE locations (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  slug text NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9-]+$'),
  name text NOT NULL,
  timezone text NOT NULL,
  address text NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE staff_members (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  location_id bigint NOT NULL REFERENCES locations(id) ON DELETE RESTRICT,
  email text NOT NULL UNIQUE CHECK (position('@' in email) > 1),
  full_name text NOT NULL,
  role text NOT NULL CHECK (role IN ('stylist', 'therapist', 'consultant', 'manager')),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX staff_members_location_id_idx ON staff_members (location_id);

CREATE TABLE customers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email text NOT NULL UNIQUE CHECK (position('@' in email) > 1),
  full_name text NOT NULL,
  phone text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE services (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  slug text NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9-]+$'),
  name text NOT NULL,
  duration_minutes integer NOT NULL CHECK (duration_minutes > 0 AND duration_minutes <= 480),
  buffer_minutes integer NOT NULL DEFAULT 0 CHECK (buffer_minutes >= 0 AND buffer_minutes <= 120),
  price_cents bigint NOT NULL CHECK (price_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE staff_services (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  staff_member_id bigint NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  service_id bigint NOT NULL REFERENCES services(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (staff_member_id, service_id)
);

CREATE INDEX staff_services_service_id_idx ON staff_services (service_id);

CREATE TABLE working_hours (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  staff_member_id bigint NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  -- 0 is Sunday through 6 for Saturday to match EXTRACT(DOW FROM ...).
  day_of_week smallint NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
  start_time time NOT NULL,
  end_time time NOT NULL,
  CHECK (end_time > start_time),
  UNIQUE (staff_member_id, day_of_week, start_time)
);

CREATE TABLE time_off_blocks (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  staff_member_id bigint NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  reason text NOT NULL CHECK (reason IN ('vacation', 'sick', 'training', 'personal')),
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_at > starts_at),
  -- Prevent overlapping absences for the same staff member.
  CONSTRAINT time_off_blocks_no_overlap EXCLUDE USING gist (
    staff_member_id WITH =,
    tstzrange(starts_at, ends_at, '[)') WITH &&
  )
);

CREATE INDEX time_off_blocks_staff_starts_idx ON time_off_blocks (staff_member_id, starts_at);

CREATE TABLE bookings (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  booking_code text NOT NULL UNIQUE CHECK (booking_code ~ '^BK-[A-Z0-9]{6}$'),
  location_id bigint NOT NULL REFERENCES locations(id) ON DELETE RESTRICT,
  staff_member_id bigint NOT NULL REFERENCES staff_members(id) ON DELETE RESTRICT,
  customer_id bigint NOT NULL REFERENCES customers(id) ON DELETE RESTRICT,
  service_id bigint NOT NULL REFERENCES services(id) ON DELETE RESTRICT,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'confirmed' CHECK (status IN ('pending', 'confirmed', 'completed', 'cancelled', 'no_show')),
  -- Snapshot price at booking time so later service price edits do not rewrite past bookings.
  price_cents bigint NOT NULL CHECK (price_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  cancelled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_at > starts_at),
  CHECK ((status = 'cancelled') = (cancelled_at IS NOT NULL)),
  -- Guarantee the assigned staff member actually performs the booked service.
  FOREIGN KEY (staff_member_id, service_id) REFERENCES staff_services (staff_member_id, service_id) ON DELETE RESTRICT,
  -- Half-open ranges allow back-to-back bookings while blocking any active overlap.
  CONSTRAINT bookings_no_staff_overlap EXCLUDE USING gist (
    staff_member_id WITH =,
    tstzrange(starts_at, ends_at, '[)') WITH &&
  ) WHERE (status IN ('pending', 'confirmed'))
);

CREATE INDEX bookings_location_starts_idx ON bookings (location_id, starts_at);
CREATE INDEX bookings_staff_starts_idx ON bookings (staff_member_id, starts_at);
CREATE INDEX bookings_customer_starts_idx ON bookings (customer_id, starts_at DESC);
CREATE INDEX bookings_service_id_idx ON bookings (service_id);

CREATE TABLE booking_payments (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  booking_id bigint NOT NULL REFERENCES bookings(id) ON DELETE RESTRICT,
  amount_cents bigint NOT NULL CHECK (amount_cents > 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  method text NOT NULL CHECK (method IN ('card', 'cash', 'transfer')),
  status text NOT NULL CHECK (status IN ('pending', 'captured', 'refunded', 'failed')),
  paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((status IN ('captured', 'refunded')) = (paid_at IS NOT NULL))
);

-- Allow failed retries or refunds while ensuring a booking is only captured once.
CREATE UNIQUE INDEX booking_payments_one_captured_idx ON booking_payments (booking_id) WHERE status = 'captured';
CREATE INDEX booking_payments_booking_id_idx ON booking_payments (booking_id);

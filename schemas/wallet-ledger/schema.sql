CREATE TABLE customers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email text NOT NULL,
  full_name text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX customers_email_key ON customers (lower(email));

CREATE TABLE currencies (
  code char(3) PRIMARY KEY CHECK (code = upper(code)),
  name text NOT NULL,
  minor_digits smallint NOT NULL CHECK (minor_digits BETWEEN 0 AND 4)
);

-- System accounts have no customer. They may go below zero, because money entering the app has to come from somewhere.
CREATE TABLE accounts (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code text NOT NULL UNIQUE,
  customer_id bigint REFERENCES customers (id) ON DELETE RESTRICT,
  kind text NOT NULL CHECK (kind IN ('wallet', 'bank_clearing', 'fees')),
  currency char(3) NOT NULL REFERENCES currencies (code),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'frozen', 'closed')),
  balance_cents bigint NOT NULL DEFAULT 0,
  held_cents bigint NOT NULL DEFAULT 0 CHECK (held_cents >= 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, currency),
  CHECK ((kind = 'wallet') = (customer_id IS NOT NULL)),
  CONSTRAINT wallet_cannot_overspend CHECK (kind <> 'wallet' OR balance_cents >= held_cents)
);
CREATE UNIQUE INDEX accounts_one_wallet_per_currency ON accounts (customer_id, currency) WHERE kind = 'wallet';
CREATE INDEX accounts_customer_id_idx ON accounts (customer_id);
CREATE INDEX accounts_currency_idx ON accounts (currency);

CREATE TABLE idempotency_keys (
  key text PRIMARY KEY,
  -- A repeated key with a different request is a client bug, so the app compares this hash before it answers.
  request_hash text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE transfers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  idempotency_key text NOT NULL UNIQUE REFERENCES idempotency_keys (key) ON DELETE RESTRICT,
  kind text NOT NULL CHECK (kind IN ('deposit', 'withdrawal', 'payment', 'refund')),
  currency char(3) NOT NULL REFERENCES currencies (code),
  description text NOT NULL,
  refund_of_id bigint REFERENCES transfers (id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, currency),
  CHECK ((kind = 'refund') = (refund_of_id IS NOT NULL))
);
CREATE INDEX transfers_currency_idx ON transfers (currency);
CREATE INDEX transfers_refund_of_id_idx ON transfers (refund_of_id);

-- A positive amount adds to the account, a negative amount takes from it.
CREATE TABLE entries (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  transfer_id bigint NOT NULL,
  account_id bigint NOT NULL,
  currency char(3) NOT NULL,
  amount_cents bigint NOT NULL CHECK (amount_cents <> 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (transfer_id, account_id),
  -- Both keys carry the currency, so an entry can never mix two currencies.
  FOREIGN KEY (transfer_id, currency) REFERENCES transfers (id, currency) ON DELETE RESTRICT,
  FOREIGN KEY (account_id, currency) REFERENCES accounts (id, currency) ON DELETE RESTRICT
);
CREATE INDEX entries_account_id_created_at_idx ON entries (account_id, created_at DESC);

CREATE TABLE holds (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  account_id bigint NOT NULL REFERENCES accounts (id) ON DELETE RESTRICT,
  amount_cents bigint NOT NULL CHECK (amount_cents > 0),
  reason text NOT NULL,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'captured', 'released')),
  captured_by_id bigint UNIQUE REFERENCES transfers (id) ON DELETE RESTRICT,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (expires_at > created_at),
  CHECK ((status = 'captured') = (captured_by_id IS NOT NULL))
);
CREATE INDEX holds_account_id_idx ON holds (account_id);
CREATE INDEX holds_active_expires_at_idx ON holds (expires_at) WHERE status = 'active';

CREATE TABLE statements (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  account_id bigint NOT NULL REFERENCES accounts (id) ON DELETE RESTRICT,
  month date NOT NULL CHECK (extract(day FROM month) = 1),
  closing_balance_cents bigint NOT NULL,
  UNIQUE (account_id, month)
);

-- The row lock taken by this UPDATE also makes two payments from one wallet wait for each other.
CREATE FUNCTION apply_entry() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  UPDATE accounts SET balance_cents = balance_cents + NEW.amount_cents
  WHERE id = NEW.account_id AND status = 'active';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'account % is not active', NEW.account_id USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER entries_apply AFTER INSERT ON entries FOR EACH ROW EXECUTE FUNCTION apply_entry();

CREATE FUNCTION apply_hold() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND (OLD.status <> 'active' OR NEW.amount_cents <> OLD.amount_cents OR NEW.account_id <> OLD.account_id) THEN
    RAISE EXCEPTION 'a finished hold cannot change, and an amount or account never can' USING ERRCODE = 'check_violation';
  END IF;
  IF TG_OP = 'INSERT' AND NEW.status = 'active' THEN
    UPDATE accounts SET held_cents = held_cents + NEW.amount_cents WHERE id = NEW.account_id;
  ELSIF TG_OP = 'UPDATE' AND NEW.status <> 'active' THEN
    UPDATE accounts SET held_cents = held_cents - NEW.amount_cents WHERE id = NEW.account_id;
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER holds_apply AFTER INSERT OR UPDATE ON holds FOR EACH ROW EXECUTE FUNCTION apply_hold();

CREATE FUNCTION check_transfer_balances() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  checked_id bigint;
BEGIN
  IF TG_TABLE_NAME = 'transfers' THEN checked_id := NEW.id; ELSE checked_id := NEW.transfer_id; END IF;
  IF (SELECT count(*) < 2 OR sum(amount_cents) <> 0 FROM entries WHERE transfer_id = checked_id) THEN
    RAISE EXCEPTION 'transfer % does not add up to zero', checked_id USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END $$;
-- Deferred to COMMIT, because a transfer cannot balance until its last entry is written.
CREATE CONSTRAINT TRIGGER transfers_balance AFTER INSERT ON transfers
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_transfer_balances();
CREATE CONSTRAINT TRIGGER entries_balance AFTER INSERT ON entries
  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_transfer_balances();

CREATE FUNCTION refuse_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'rows in % are kept: write a refund, or release the hold', TG_TABLE_NAME USING ERRCODE = 'restrict_violation';
END $$;
CREATE TRIGGER entries_append_only BEFORE UPDATE OR DELETE OR TRUNCATE ON entries
  FOR EACH STATEMENT EXECUTE FUNCTION refuse_change();
CREATE TRIGGER transfers_append_only BEFORE UPDATE OR DELETE OR TRUNCATE ON transfers
  FOR EACH STATEMENT EXECUTE FUNCTION refuse_change();
CREATE TRIGGER holds_keep BEFORE DELETE OR TRUNCATE ON holds
  FOR EACH STATEMENT EXECUTE FUNCTION refuse_change();

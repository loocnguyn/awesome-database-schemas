-- A wallet cannot spend more than it has.
DO $$
BEGIN
  INSERT INTO entries (transfer_id, account_id, currency, amount_cents)
  SELECT t.id, a.id, 'USD', -99999999 FROM transfers t, accounts a
  WHERE t.idempotency_key = 'dep-mai-1' AND a.code = 'omar-usd';
  RAISE EXCEPTION 'accepted bad data: overspent wallet';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- Held money cannot be spent: the wallet has 45950, but 12000 of it is held.
DO $$
BEGIN
  INSERT INTO entries (transfer_id, account_id, currency, amount_cents)
  SELECT t.id, a.id, 'USD', -40000 FROM transfers t, accounts a
  WHERE t.idempotency_key = 'wd-omar-1' AND a.code = 'mai-usd';
  RAISE EXCEPTION 'accepted bad data: held money spent';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A transfer with only one side is refused.
DO $$
BEGIN
  INSERT INTO idempotency_keys (key, request_hash) VALUES ('one-sided', 'x');
  INSERT INTO transfers (idempotency_key, kind, currency, description) VALUES ('one-sided', 'deposit', 'USD', 'Money from nowhere');
  INSERT INTO entries (transfer_id, account_id, currency, amount_cents)
  SELECT t.id, a.id, 'USD', 1000 FROM transfers t, accounts a
  WHERE t.idempotency_key = 'one-sided' AND a.code = 'mai-usd';
  SET CONSTRAINTS ALL IMMEDIATE;
  RAISE EXCEPTION 'accepted bad data: one-sided transfer';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- The same request cannot move money twice.
DO $$
BEGIN
  INSERT INTO transfers (idempotency_key, kind, currency, description) VALUES ('pay-mai-omar-1', 'payment', 'USD', 'Dinner again');
  RAISE EXCEPTION 'accepted bad data: repeated request';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- An entry cannot use a currency the account does not have.
DO $$
BEGIN
  INSERT INTO entries (transfer_id, account_id, currency, amount_cents)
  SELECT t.id, a.id, 'USD', 100 FROM transfers t, accounts a
  WHERE t.idempotency_key = 'dep-mai-1' AND a.code = 'lena-eur';
  SET CONSTRAINTS ALL IMMEDIATE;
  RAISE EXCEPTION 'accepted bad data: mixed currencies';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- History cannot be edited.
DO $$
BEGIN
  UPDATE entries SET amount_cents = amount_cents * 2 WHERE amount_cents > 0;
  RAISE EXCEPTION 'accepted bad data: edited entry';
EXCEPTION
  WHEN restrict_violation THEN NULL;
END $$;

-- History cannot be deleted.
DO $$
BEGIN
  DELETE FROM entries;
  RAISE EXCEPTION 'accepted bad data: deleted entries';
EXCEPTION
  WHEN restrict_violation THEN NULL;
END $$;

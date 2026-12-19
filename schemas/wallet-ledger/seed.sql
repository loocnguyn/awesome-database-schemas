INSERT INTO currencies (code, name, minor_digits) VALUES
  ('USD', 'US dollar', 2),
  ('EUR', 'Euro', 2),
  ('VND', 'Vietnamese dong', 0);

INSERT INTO customers (email, full_name, created_at) VALUES
  ('mai@example.com', 'Mai Tran', '2026-01-05 09:00+00'),
  ('omar@example.com', 'Omar Haddad', '2026-01-06 10:30+00'),
  ('lena@example.com', 'Lena Fischer', '2026-01-09 14:15+00');

INSERT INTO accounts (code, customer_id, kind, currency, created_at)
SELECT v.code, c.id, v.kind, v.currency, '2026-01-10 00:00+00'
FROM (VALUES
  ('bank-usd', NULL, 'bank_clearing', 'USD'),
  ('bank-eur', NULL, 'bank_clearing', 'EUR'),
  ('fees-usd', NULL, 'fees', 'USD'),
  ('mai-usd', 'mai@example.com', 'wallet', 'USD'),
  ('omar-usd', 'omar@example.com', 'wallet', 'USD'),
  ('lena-eur', 'lena@example.com', 'wallet', 'EUR')
) AS v (code, email, kind, currency)
LEFT JOIN customers c ON c.email = v.email;

INSERT INTO idempotency_keys (key, request_hash, created_at)
SELECT key, md5(key), created_at::timestamptz
FROM (VALUES
  ('dep-mai-1', '2026-01-12 08:00+00'),
  ('dep-lena-1', '2026-01-12 09:00+00'),
  ('pay-mai-omar-1', '2026-01-15 12:00+00'),
  ('pay-mai-omar-2', '2026-01-20 18:30+00'),
  ('refund-omar-mai-2', '2026-01-21 07:45+00'),
  ('wd-omar-1', '2026-02-02 11:00+00')
) AS v (key, created_at);

-- One transaction: the balance rule is checked at COMMIT, after the entries exist.
BEGIN;

INSERT INTO transfers (idempotency_key, kind, currency, description, created_at)
SELECT k.key, v.kind, v.currency, v.description, k.created_at
FROM (VALUES
  ('dep-mai-1', 'deposit', 'USD', 'Bank deposit'),
  ('dep-lena-1', 'deposit', 'EUR', 'Bank deposit'),
  ('pay-mai-omar-1', 'payment', 'USD', 'Dinner'),
  ('pay-mai-omar-2', 'payment', 'USD', 'Concert ticket'),
  ('wd-omar-1', 'withdrawal', 'USD', 'To bank account')
) AS v (key, kind, currency, description)
JOIN idempotency_keys k ON k.key = v.key;

INSERT INTO transfers (idempotency_key, kind, currency, description, refund_of_id, created_at)
SELECT k.key, 'refund', t.currency, 'Concert cancelled', t.id, k.created_at
FROM idempotency_keys k
JOIN transfers t ON t.idempotency_key = 'pay-mai-omar-2'
WHERE k.key = 'refund-omar-mai-2';

INSERT INTO entries (transfer_id, account_id, currency, amount_cents, created_at)
SELECT t.id, a.id, t.currency, v.amount_cents, t.created_at
FROM (VALUES
  (1, 'dep-mai-1', 'bank-usd', -50000),
  (2, 'dep-mai-1', 'mai-usd', 50000),
  (3, 'dep-lena-1', 'bank-eur', -20000),
  (4, 'dep-lena-1', 'lena-eur', 20000),
  (5, 'pay-mai-omar-1', 'mai-usd', -4050),
  (6, 'pay-mai-omar-1', 'omar-usd', 4000),
  (7, 'pay-mai-omar-1', 'fees-usd', 50),
  (8, 'pay-mai-omar-2', 'mai-usd', -7500),
  (9, 'pay-mai-omar-2', 'omar-usd', 7500),
  (10, 'refund-omar-mai-2', 'omar-usd', -7500),
  (11, 'refund-omar-mai-2', 'mai-usd', 7500),
  (12, 'wd-omar-1', 'omar-usd', -1500),
  (13, 'wd-omar-1', 'bank-usd', 1500)
) AS v (step, key, account_code, amount_cents)
JOIN transfers t ON t.idempotency_key = v.key
JOIN accounts a ON a.code = v.account_code
ORDER BY v.step;

COMMIT;

INSERT INTO holds (account_id, amount_cents, reason, expires_at, created_at)
SELECT a.id, v.amount_cents, v.reason, v.expires_at::timestamptz, v.created_at::timestamptz
FROM (VALUES
  ('mai-usd', 12000, 'Hotel deposit', '2026-02-10 00:00+00', '2026-02-03 10:00+00'),
  ('mai-usd', 3000, 'Bike rental', '2026-02-05 00:00+00', '2026-02-04 09:00+00'),
  ('lena-eur', 2500, 'Fuel pump', '2026-02-06 00:00+00', '2026-02-05 16:00+00')
) AS v (account_code, amount_cents, reason, expires_at, created_at)
JOIN accounts a ON a.code = v.account_code;

UPDATE holds SET status = 'released' WHERE reason = 'Bike rental';

INSERT INTO statements (account_id, month, closing_balance_cents)
SELECT a.id, '2026-01-01', COALESCE(sum(e.amount_cents), 0)
FROM accounts a
LEFT JOIN entries e ON e.account_id = a.id AND e.created_at < '2026-02-01 00:00+00'
WHERE a.kind = 'wallet'
GROUP BY a.id;

-- Wallet screen: balance, held money and what can be spent now.
SELECT a.currency, a.balance_cents, a.held_cents, a.balance_cents - a.held_cents AS available_cents
FROM accounts a
JOIN customers c ON c.id = a.customer_id
WHERE c.email = 'mai@example.com'
ORDER BY a.currency;

-- History screen: newest movements with the balance after each one.
SELECT e.created_at, t.kind, t.description, e.amount_cents,
       sum(e.amount_cents) OVER (ORDER BY e.created_at, e.id) AS balance_after_cents
FROM entries e
JOIN transfers t ON t.id = e.transfer_id
JOIN accounts a ON a.id = e.account_id
WHERE a.code = 'mai-usd'
ORDER BY e.created_at DESC, e.id DESC
LIMIT 20;

-- Receipt: every side of one transfer.
SELECT a.code, e.amount_cents, e.currency
FROM entries e
JOIN transfers t ON t.id = e.transfer_id
JOIN accounts a ON a.id = e.account_id
WHERE t.idempotency_key = 'pay-mai-omar-1'
ORDER BY e.amount_cents;

-- Retry of a request: find the transfer that the same key already made.
SELECT t.id, t.kind, k.request_hash
FROM idempotency_keys k
JOIN transfers t ON t.idempotency_key = k.key
WHERE k.key = 'pay-mai-omar-1';

-- Cleanup job: active holds that have expired and should be released.
SELECT h.id, a.code, h.amount_cents
FROM holds h
JOIN accounts a ON a.id = h.account_id
WHERE h.status = 'active' AND h.expires_at < '2026-02-08 00:00+00'
ORDER BY h.expires_at;

-- Nightly audit: the ledger of each currency must add up to zero, and wrong_balances must be 0.
SELECT a.currency, sum(a.entry_sum) AS ledger_total_cents,
       count(*) FILTER (WHERE a.balance_cents <> a.entry_sum) AS wrong_balances
FROM (
  SELECT acc.currency, acc.balance_cents, COALESCE(sum(e.amount_cents), 0) AS entry_sum
  FROM accounts acc
  LEFT JOIN entries e ON e.account_id = acc.id
  GROUP BY acc.id
) a
GROUP BY a.currency;

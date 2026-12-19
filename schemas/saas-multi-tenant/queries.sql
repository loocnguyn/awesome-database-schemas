-- Workspace switcher listing every organisation a user belongs to with their role and plan.
SELECT
  o.slug AS org_slug,
  o.name AS org_name,
  m.role,
  pl.name AS plan_name,
  sub.status AS subscription_status
FROM memberships m
JOIN users u ON u.id = m.user_id
JOIN organisations o ON o.id = m.org_id
LEFT JOIN subscriptions sub
  ON sub.org_id = o.id
 AND sub.status IN ('trialing', 'active', 'past_due')
LEFT JOIN plans pl ON pl.id = sub.plan_id
WHERE u.email = 'sofia.mendez@example.com'
  AND m.status = 'active'
ORDER BY o.name;

-- Project dashboard for Acme Labs with owner name and open task counts.
SELECT
  p.slug AS project_slug,
  p.name AS project_name,
  u.full_name AS owner_name,
  count(pt.id) FILTER (WHERE pt.status IN ('todo', 'in_progress')) AS open_tasks,
  count(pt.id) FILTER (WHERE pt.status = 'done') AS completed_tasks
FROM projects p
JOIN organisations o ON o.id = p.org_id
JOIN users u ON u.id = p.owner_user_id
LEFT JOIN project_tasks pt
  ON pt.org_id = p.org_id
 AND pt.project_id = p.id
WHERE o.slug = 'acme-labs'
  AND p.status = 'active'
GROUP BY p.slug, p.name, u.full_name
ORDER BY p.name;

-- Billing seat check comparing active members against each organisation's plan seat limit.
SELECT
  o.slug AS org_slug,
  pl.code AS plan_code,
  pl.seat_limit,
  count(m.id) FILTER (WHERE m.status = 'active') AS active_seats,
  pl.seat_limit - count(m.id) FILTER (WHERE m.status = 'active') AS seats_remaining
FROM organisations o
JOIN subscriptions sub
  ON sub.org_id = o.id
 AND sub.status IN ('trialing', 'active', 'past_due')
JOIN plans pl ON pl.id = sub.plan_id
LEFT JOIN memberships m ON m.org_id = o.id
WHERE o.status = 'active'
GROUP BY o.slug, pl.code, pl.seat_limit
ORDER BY o.slug;

-- Team settings screen showing pending invitations for Acme Labs.
SELECT
  inv.email,
  inv.role,
  u.full_name AS invited_by,
  inv.expires_at
FROM invitations inv
JOIN organisations o ON o.id = inv.org_id
JOIN users u ON u.id = inv.invited_by_user_id
WHERE o.slug = 'acme-labs'
  AND inv.status = 'pending'
ORDER BY inv.expires_at;

-- Security audit feed for Acme Labs showing newest actions first.
SELECT
  al.created_at,
  al.action,
  al.entity_type,
  COALESCE(u.email, 'system') AS actor_email,
  p.slug AS project_slug,
  al.metadata
FROM audit_logs al
JOIN organisations o ON o.id = al.org_id
LEFT JOIN users u ON u.id = al.actor_user_id
LEFT JOIN projects p ON p.org_id = al.org_id AND p.id = al.project_id
WHERE o.slug = 'acme-labs'
ORDER BY al.created_at DESC;

-- Finance report computing normalized monthly recurring revenue by plan.
SELECT
  pl.code AS plan_code,
  sub.currency,
  count(sub.id) AS open_subscriptions,
  sum(
    CASE
      WHEN pl.billing_interval = 'year' THEN sub.price_cents / 12
      ELSE sub.price_cents
    END
  ) AS normalized_mrr_cents
FROM subscriptions sub
JOIN plans pl ON pl.id = sub.plan_id
WHERE sub.status IN ('trialing', 'active', 'past_due')
GROUP BY pl.code, sub.currency
ORDER BY normalized_mrr_cents DESC;

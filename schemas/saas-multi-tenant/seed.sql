INSERT INTO plans (code, name, billing_interval, price_cents, currency, seat_limit, is_active, created_at) VALUES
  ('starter-monthly', 'Starter Monthly', 'month', 2900, 'USD', 5, true, '2025-01-01T00:00:00Z'),
  ('growth-monthly', 'Growth Monthly', 'month', 9900, 'USD', 25, true, '2025-01-01T00:00:00Z'),
  ('enterprise-annual', 'Enterprise Annual', 'year', 99000, 'USD', 200, true, '2025-01-01T00:00:00Z');

INSERT INTO organisations (slug, name, status, created_at) VALUES
  ('acme-labs', 'Acme Labs', 'active', '2025-02-01T09:00:00Z'),
  ('northwind-ops', 'Northwind Ops', 'active', '2025-03-10T10:30:00Z'),
  ('harbor-studio', 'Harbor Studio', 'active', '2025-06-15T14:00:00Z');

INSERT INTO users (email, full_name, status, created_at) VALUES
  ('maya.lin@example.com', 'Maya Lin', 'active', '2025-02-01T08:55:00Z'),
  ('omar.farouk@example.com', 'Omar Farouk', 'active', '2025-02-02T10:00:00Z'),
  ('sofia.mendez@example.com', 'Sofia Mendez', 'active', '2025-02-10T11:00:00Z'),
  ('liam.grant@example.com', 'Liam Grant', 'active', '2025-03-10T10:20:00Z'),
  ('chloe.park@example.com', 'Chloe Park', 'active', '2025-03-12T09:00:00Z'),
  ('noah.brenner@example.com', 'Noah Brenner', 'active', '2025-06-15T13:50:00Z');

INSERT INTO memberships (org_id, user_id, role, status, joined_at)
SELECT o.id, u.id, v.role, v.status, v.joined_at
FROM (VALUES
  ('acme-labs', 'maya.lin@example.com', 'owner', 'active', '2025-02-01T09:00:00Z'::timestamptz),
  ('acme-labs', 'omar.farouk@example.com', 'admin', 'active', '2025-02-02T10:30:00Z'::timestamptz),
  ('acme-labs', 'sofia.mendez@example.com', 'member', 'active', '2025-02-12T15:00:00Z'::timestamptz),
  ('northwind-ops', 'liam.grant@example.com', 'owner', 'active', '2025-03-10T10:30:00Z'::timestamptz),
  ('northwind-ops', 'chloe.park@example.com', 'admin', 'active', '2025-03-12T09:15:00Z'::timestamptz),
  ('northwind-ops', 'sofia.mendez@example.com', 'viewer', 'active', '2025-04-01T12:00:00Z'::timestamptz),
  ('harbor-studio', 'noah.brenner@example.com', 'owner', 'active', '2025-06-15T14:00:00Z'::timestamptz),
  ('harbor-studio', 'maya.lin@example.com', 'admin', 'active', '2025-06-16T09:00:00Z'::timestamptz)
) AS v(org_slug, user_email, role, status, joined_at)
JOIN organisations o ON o.slug = v.org_slug
JOIN users u ON u.email = v.user_email;

INSERT INTO invitations (org_id, email, role, token_hash, invited_by_user_id, status, expires_at, accepted_at, created_at)
SELECT o.id, v.email, v.role, v.token_hash, u.id, v.status, v.expires_at, v.accepted_at, v.created_at
FROM (VALUES
  ('acme-labs', 'diego.ruiz@example.com', 'member', 'hash_inv_acme_001', 'maya.lin@example.com', 'pending', '2025-09-20T09:00:00Z'::timestamptz, NULL::timestamptz, '2025-09-13T09:00:00Z'::timestamptz),
  ('acme-labs', 'sofia.mendez@example.com', 'member', 'hash_inv_acme_002', 'omar.farouk@example.com', 'accepted', '2025-02-18T11:00:00Z'::timestamptz, '2025-02-12T15:00:00Z'::timestamptz, '2025-02-11T11:00:00Z'::timestamptz),
  ('northwind-ops', 'tara.singh@example.com', 'member', 'hash_inv_nw_001', 'liam.grant@example.com', 'pending', '2025-09-25T10:00:00Z'::timestamptz, NULL::timestamptz, '2025-09-18T10:00:00Z'::timestamptz),
  ('harbor-studio', 'alex.kerr@example.com', 'viewer', 'hash_inv_hb_001', 'noah.brenner@example.com', 'revoked', '2025-07-01T14:00:00Z'::timestamptz, NULL::timestamptz, '2025-06-20T14:00:00Z'::timestamptz)
) AS v(org_slug, email, role, token_hash, inviter_email, status, expires_at, accepted_at, created_at)
JOIN organisations o ON o.slug = v.org_slug
JOIN users u ON u.email = v.inviter_email;

INSERT INTO subscriptions (org_id, plan_id, status, price_cents, currency, current_period_start, current_period_end, cancelled_at, created_at)
SELECT o.id, p.id, v.status, p.price_cents, p.currency, v.period_start, v.period_end, v.cancelled_at, v.created_at
FROM (VALUES
  ('acme-labs', 'starter-monthly', 'cancelled', '2025-02-01T00:00:00Z'::timestamptz, '2025-03-01T00:00:00Z'::timestamptz, '2025-02-28T18:00:00Z'::timestamptz, '2025-02-01T09:05:00Z'::timestamptz),
  ('acme-labs', 'growth-monthly', 'active', '2025-09-01T00:00:00Z'::timestamptz, '2025-10-01T00:00:00Z'::timestamptz, NULL::timestamptz, '2025-03-01T00:00:00Z'::timestamptz),
  ('northwind-ops', 'enterprise-annual', 'active', '2025-03-10T00:00:00Z'::timestamptz, '2026-03-10T00:00:00Z'::timestamptz, NULL::timestamptz, '2025-03-10T10:35:00Z'::timestamptz),
  ('harbor-studio', 'starter-monthly', 'trialing', '2025-09-01T00:00:00Z'::timestamptz, '2025-09-15T00:00:00Z'::timestamptz, NULL::timestamptz, '2025-09-01T08:00:00Z'::timestamptz)
) AS v(org_slug, plan_code, status, period_start, period_end, cancelled_at, created_at)
JOIN organisations o ON o.slug = v.org_slug
JOIN plans p ON p.code = v.plan_code;

INSERT INTO projects (org_id, slug, name, owner_user_id, status, created_at)
SELECT o.id, v.project_slug, v.project_name, u.id, v.status, v.created_at
FROM (VALUES
  ('acme-labs', 'billing-v2', 'Billing V2', 'maya.lin@example.com', 'active', '2025-03-05T10:00:00Z'::timestamptz),
  ('acme-labs', 'mobile-app', 'Mobile App', 'omar.farouk@example.com', 'active', '2025-04-12T11:00:00Z'::timestamptz),
  ('northwind-ops', 'fleet-tracker', 'Fleet Tracker', 'liam.grant@example.com', 'active', '2025-03-15T09:00:00Z'::timestamptz),
  ('northwind-ops', 'warehouse-sync', 'Warehouse Sync', 'chloe.park@example.com', 'active', '2025-05-02T14:00:00Z'::timestamptz),
  ('harbor-studio', 'brand-refresh', 'Brand Refresh', 'noah.brenner@example.com', 'active', '2025-06-18T10:00:00Z'::timestamptz)
) AS v(org_slug, project_slug, project_name, owner_email, status, created_at)
JOIN organisations o ON o.slug = v.org_slug
JOIN users u ON u.email = v.owner_email;

INSERT INTO project_tasks (org_id, project_id, assignee_user_id, title, status, due_at, created_at)
SELECT o.id, p.id, u.id, v.title, v.status, v.due_at, v.created_at
FROM (VALUES
  ('acme-labs', 'billing-v2', 'omar.farouk@example.com', 'Implement webhook retries', 'in_progress', '2025-09-22T17:00:00Z'::timestamptz, '2025-09-05T09:00:00Z'::timestamptz),
  ('acme-labs', 'billing-v2', 'sofia.mendez@example.com', 'Add invoice PDF export', 'todo', '2025-09-28T17:00:00Z'::timestamptz, '2025-09-06T10:00:00Z'::timestamptz),
  ('acme-labs', 'billing-v2', 'maya.lin@example.com', 'Migrate tax rate table', 'done', '2025-09-10T17:00:00Z'::timestamptz, '2025-09-01T11:00:00Z'::timestamptz),
  ('acme-labs', 'mobile-app', NULL, 'Offline cache sync', 'todo', '2025-10-05T17:00:00Z'::timestamptz, '2025-09-08T12:00:00Z'::timestamptz),
  ('northwind-ops', 'fleet-tracker', 'chloe.park@example.com', 'GPS geofence alerts', 'in_progress', '2025-09-25T17:00:00Z'::timestamptz, '2025-09-04T08:30:00Z'::timestamptz),
  ('northwind-ops', 'fleet-tracker', 'liam.grant@example.com', 'Driver shift export', 'done', '2025-09-12T17:00:00Z'::timestamptz, '2025-09-02T09:00:00Z'::timestamptz),
  ('northwind-ops', 'warehouse-sync', 'chloe.park@example.com', 'Barcode scanner API', 'todo', '2025-10-01T17:00:00Z'::timestamptz, '2025-09-10T13:00:00Z'::timestamptz),
  ('harbor-studio', 'brand-refresh', 'maya.lin@example.com', 'Homepage layout audit', 'in_progress', '2025-09-24T17:00:00Z'::timestamptz, '2025-09-07T15:00:00Z'::timestamptz)
) AS v(org_slug, project_slug, assignee_email, title, status, due_at, created_at)
JOIN organisations o ON o.slug = v.org_slug
JOIN projects p ON p.org_id = o.id AND p.slug = v.project_slug
LEFT JOIN users u ON u.email = v.assignee_email;

INSERT INTO audit_logs (org_id, actor_user_id, project_id, action, entity_type, entity_id, metadata, created_at)
SELECT o.id, u.id, p.id, 'project.created', 'project', p.id, jsonb_build_object('slug', p.slug), p.created_at
FROM projects p
JOIN organisations o ON o.id = p.org_id
JOIN users u ON u.id = p.owner_user_id
WHERE (o.slug, p.slug) IN (
  ('acme-labs', 'billing-v2'),
  ('northwind-ops', 'fleet-tracker'),
  ('harbor-studio', 'brand-refresh')
);

INSERT INTO audit_logs (org_id, actor_user_id, project_id, action, entity_type, entity_id, metadata, created_at)
SELECT o.id, inv.invited_by_user_id, NULL, 'member.invited', 'invitation', inv.id, jsonb_build_object('email', inv.email, 'role', inv.role), inv.created_at
FROM invitations inv
JOIN organisations o ON o.id = inv.org_id
WHERE inv.token_hash = 'hash_inv_acme_001';

INSERT INTO audit_logs (org_id, actor_user_id, project_id, action, entity_type, entity_id, metadata, created_at)
SELECT o.id, NULL, NULL, 'subscription.activated', 'subscription', sub.id, jsonb_build_object('plan_code', pl.code), sub.created_at
FROM subscriptions sub
JOIN organisations o ON o.id = sub.org_id
JOIN plans pl ON pl.id = sub.plan_id
WHERE o.slug = 'acme-labs' AND sub.status = 'active';

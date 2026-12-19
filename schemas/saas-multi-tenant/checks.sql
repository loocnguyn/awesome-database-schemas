-- A project cannot be owned by a user who only belongs to another organisation.
DO $$
DECLARE
  v_acme_org_id bigint;
  v_liam_user_id bigint;
BEGIN
  SELECT id INTO STRICT v_acme_org_id FROM organisations WHERE slug = 'acme-labs';
  SELECT id INTO STRICT v_liam_user_id FROM users WHERE email = 'liam.grant@example.com';

  INSERT INTO projects (org_id, slug, name, owner_user_id, status, created_at)
  VALUES (v_acme_org_id, 'cross-tenant-proj', 'Cross Tenant Project', v_liam_user_id, 'active', '2025-09-15T10:00:00Z');

  RAISE EXCEPTION 'accepted bad data: cross-tenant project owner';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- A task inside one organisation cannot point to a project owned by another organisation.
DO $$
DECLARE
  v_acme_org_id bigint;
  v_northwind_project_id bigint;
BEGIN
  SELECT id INTO STRICT v_acme_org_id FROM organisations WHERE slug = 'acme-labs';

  SELECT p.id INTO STRICT v_northwind_project_id
  FROM projects p
  JOIN organisations o ON o.id = p.org_id
  WHERE o.slug = 'northwind-ops' AND p.slug = 'fleet-tracker';

  INSERT INTO project_tasks (org_id, project_id, assignee_user_id, title, status, created_at)
  VALUES (v_acme_org_id, v_northwind_project_id, NULL, 'Cross tenant task', 'todo', '2025-09-15T10:00:00Z');

  RAISE EXCEPTION 'accepted bad data: cross-tenant project task';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- An invitation for one organisation cannot be sent by a user from another organisation.
DO $$
DECLARE
  v_harbor_org_id bigint;
  v_omar_user_id bigint;
BEGIN
  SELECT id INTO STRICT v_harbor_org_id FROM organisations WHERE slug = 'harbor-studio';
  SELECT id INTO STRICT v_omar_user_id FROM users WHERE email = 'omar.farouk@example.com';

  INSERT INTO invitations (org_id, email, role, token_hash, invited_by_user_id, status, expires_at, created_at)
  VALUES (
    v_harbor_org_id,
    'new.person@example.com',
    'member',
    'hash_inv_bad_cross_tenant',
    v_omar_user_id,
    'pending',
    '2025-09-30T10:00:00Z',
    '2025-09-15T10:00:00Z'
  );

  RAISE EXCEPTION 'accepted bad data: cross-tenant inviter';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- An organisation cannot hold two open subscriptions at the same time.
DO $$
DECLARE
  v_acme_org_id bigint;
  v_plan_id bigint;
BEGIN
  SELECT id INTO STRICT v_acme_org_id FROM organisations WHERE slug = 'acme-labs';
  SELECT id INTO STRICT v_plan_id FROM plans WHERE code = 'enterprise-annual';

  INSERT INTO subscriptions (org_id, plan_id, status, price_cents, currency, current_period_start, current_period_end, created_at)
  VALUES (
    v_acme_org_id,
    v_plan_id,
    'active',
    99000,
    'USD',
    '2025-09-15T00:00:00Z',
    '2026-09-15T00:00:00Z',
    '2025-09-15T00:00:00Z'
  );

  RAISE EXCEPTION 'accepted bad data: duplicate open subscription';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- An organisation cannot have two pending invitations to the same email ignoring case.
DO $$
DECLARE
  v_acme_org_id bigint;
  v_maya_user_id bigint;
BEGIN
  SELECT id INTO STRICT v_acme_org_id FROM organisations WHERE slug = 'acme-labs';
  SELECT id INTO STRICT v_maya_user_id FROM users WHERE email = 'maya.lin@example.com';

  INSERT INTO invitations (org_id, email, role, token_hash, invited_by_user_id, status, expires_at, created_at)
  VALUES (
    v_acme_org_id,
    'Diego.Ruiz@example.com',
    'viewer',
    'hash_inv_duplicate_email',
    v_maya_user_id,
    'pending',
    '2025-09-25T10:00:00Z',
    '2025-09-15T10:00:00Z'
  );

  RAISE EXCEPTION 'accepted bad data: duplicate pending invitation';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A subscription billing period cannot end at or before it starts.
DO $$
DECLARE
  v_harbor_org_id bigint;
  v_plan_id bigint;
BEGIN
  SELECT id INTO STRICT v_harbor_org_id FROM organisations WHERE slug = 'harbor-studio';
  SELECT id INTO STRICT v_plan_id FROM plans WHERE code = 'starter-monthly';

  INSERT INTO subscriptions (org_id, plan_id, status, price_cents, currency, current_period_start, current_period_end, cancelled_at, created_at)
  VALUES (
    v_harbor_org_id,
    v_plan_id,
    'cancelled',
    2900,
    'USD',
    '2025-09-15T00:00:00Z',
    '2025-09-15T00:00:00Z',
    '2025-09-15T00:00:00Z',
    '2025-09-14T00:00:00Z'
  );

  RAISE EXCEPTION 'accepted bad data: invalid subscription period';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A normal database role sees only the organisation named in app.org_id, and nothing when it is not set.
DO $$
DECLARE
  v_acme_org_id bigint;
  v_all_projects bigint;
  v_acme_projects bigint;
  v_seen bigint;
BEGIN
  SELECT id INTO STRICT v_acme_org_id FROM organisations WHERE slug = 'acme-labs';
  SELECT count(*), count(*) FILTER (WHERE org_id = v_acme_org_id) INTO v_all_projects, v_acme_projects FROM projects;
  IF v_acme_projects = 0 OR v_acme_projects = v_all_projects THEN
    RAISE EXCEPTION 'the seed needs projects in two organisations';
  END IF;
  CREATE ROLE tenant_check_role;
  GRANT SELECT ON projects TO tenant_check_role;
  SET LOCAL ROLE tenant_check_role;
  SELECT count(*) INTO v_seen FROM projects;
  IF v_seen <> 0 THEN RAISE EXCEPTION 'accepted bad data: projects visible without an organisation'; END IF;
  PERFORM set_config('app.org_id', v_acme_org_id::text, true);
  SELECT count(*) INTO v_seen FROM projects;
  IF v_seen <> v_acme_projects THEN RAISE EXCEPTION 'accepted bad data: projects of another organisation are visible'; END IF;
  RESET ROLE;
  PERFORM set_config('app.org_id', '', true);
  DROP OWNED BY tenant_check_role;
  DROP ROLE tenant_check_role;
END $$;

-- A normal database role cannot write into another organisation.
DO $$
DECLARE
  v_acme_org_id bigint;
  v_other_org_id bigint;
BEGIN
  SELECT id INTO STRICT v_acme_org_id FROM organisations WHERE slug = 'acme-labs';
  SELECT id INTO STRICT v_other_org_id FROM organisations WHERE slug = 'northwind-ops';
  CREATE ROLE tenant_check_role;
  GRANT INSERT ON audit_logs TO tenant_check_role;
  SET LOCAL ROLE tenant_check_role;
  PERFORM set_config('app.org_id', v_acme_org_id::text, true);
  INSERT INTO audit_logs (org_id, action, entity_type, entity_id) VALUES (v_other_org_id, 'project.deleted', 'project', 1);
  RAISE EXCEPTION 'accepted bad data: wrote into another organisation';
EXCEPTION
  WHEN insufficient_privilege THEN
    -- A missing grant has the same error code, so make sure the policy is what refused the row.
    IF SQLERRM NOT LIKE '%row-level security%' THEN RAISE; END IF;
END $$;

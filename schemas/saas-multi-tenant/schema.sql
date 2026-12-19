CREATE TABLE plans (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code text NOT NULL UNIQUE,
  name text NOT NULL,
  billing_interval text NOT NULL CHECK (billing_interval IN ('month', 'year')),
  price_cents bigint NOT NULL CHECK (price_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  seat_limit integer NOT NULL CHECK (seat_limit > 0),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE organisations (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  slug text NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
  name text NOT NULL,
  status text NOT NULL CHECK (status IN ('active', 'suspended', 'closed')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE users (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email text NOT NULL UNIQUE,
  full_name text NOT NULL,
  status text NOT NULL CHECK (status IN ('active', 'disabled')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE memberships (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  org_id bigint NOT NULL REFERENCES organisations (id) ON DELETE CASCADE,
  user_id bigint NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('owner', 'admin', 'member', 'viewer')),
  status text NOT NULL CHECK (status IN ('active', 'suspended')),
  joined_at timestamptz NOT NULL DEFAULT now(),
  -- Target for composite foreign keys so tenant rows can only reference members of the same org.
  UNIQUE (org_id, user_id)
);

CREATE INDEX memberships_user_id_idx ON memberships (user_id);

CREATE TABLE invitations (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  org_id bigint NOT NULL REFERENCES organisations (id) ON DELETE CASCADE,
  email text NOT NULL,
  role text NOT NULL CHECK (role IN ('admin', 'member', 'viewer')),
  token_hash text NOT NULL UNIQUE,
  invited_by_user_id bigint NOT NULL,
  status text NOT NULL CHECK (status IN ('pending', 'accepted', 'revoked', 'expired')),
  expires_at timestamptz NOT NULL,
  accepted_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (expires_at > created_at),
  CHECK ((status = 'accepted') = (accepted_at IS NOT NULL)),
  FOREIGN KEY (org_id, invited_by_user_id)
    REFERENCES memberships (org_id, user_id)
    ON DELETE RESTRICT
);

-- Prevents duplicate live invitations to the same address while keeping past revoked or accepted invites.
CREATE UNIQUE INDEX invitations_pending_org_email_idx
  ON invitations (org_id, lower(email))
  WHERE status = 'pending';

CREATE INDEX invitations_org_id_status_idx ON invitations (org_id, status, expires_at);
CREATE INDEX invitations_invited_by_user_id_idx ON invitations (invited_by_user_id, org_id);

CREATE TABLE subscriptions (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  org_id bigint NOT NULL REFERENCES organisations (id) ON DELETE RESTRICT,
  plan_id bigint NOT NULL REFERENCES plans (id) ON DELETE RESTRICT,
  status text NOT NULL CHECK (status IN ('trialing', 'active', 'past_due', 'cancelled')),
  price_cents bigint NOT NULL CHECK (price_cents >= 0),
  currency char(3) NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  current_period_start timestamptz NOT NULL,
  current_period_end timestamptz NOT NULL,
  cancelled_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (current_period_end > current_period_start),
  CHECK ((status = 'cancelled') = (cancelled_at IS NOT NULL))
);

-- Keeps historical cancelled subscriptions while allowing at most one open subscription per org.
CREATE UNIQUE INDEX subscriptions_one_open_per_org_idx
  ON subscriptions (org_id)
  WHERE status IN ('trialing', 'active', 'past_due');

CREATE INDEX subscriptions_org_id_idx ON subscriptions (org_id, current_period_end DESC);
CREATE INDEX subscriptions_plan_id_idx ON subscriptions (plan_id);

CREATE TABLE projects (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  org_id bigint NOT NULL REFERENCES organisations (id) ON DELETE CASCADE,
  slug text NOT NULL,
  name text NOT NULL,
  owner_user_id bigint NOT NULL,
  status text NOT NULL CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (org_id, slug),
  -- Target for composite foreign keys so tasks and audit logs cannot point to another org's project.
  UNIQUE (org_id, id),
  FOREIGN KEY (org_id, owner_user_id)
    REFERENCES memberships (org_id, user_id)
    ON DELETE RESTRICT
);

CREATE INDEX projects_owner_user_id_idx ON projects (owner_user_id, org_id);

CREATE TABLE project_tasks (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  org_id bigint NOT NULL REFERENCES organisations (id) ON DELETE CASCADE,
  project_id bigint NOT NULL,
  assignee_user_id bigint,
  title text NOT NULL,
  status text NOT NULL CHECK (status IN ('todo', 'in_progress', 'done')),
  due_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (org_id, project_id)
    REFERENCES projects (org_id, id)
    ON DELETE CASCADE,
  -- Clears only assignee_user_id if a membership is removed without nulling org_id.
  FOREIGN KEY (org_id, assignee_user_id)
    REFERENCES memberships (org_id, user_id)
    ON DELETE SET NULL (assignee_user_id)
);

CREATE INDEX project_tasks_org_id_idx ON project_tasks (org_id, project_id, status);
CREATE INDEX project_tasks_project_id_idx ON project_tasks (project_id, org_id);
CREATE INDEX project_tasks_assignee_user_id_idx ON project_tasks (assignee_user_id, org_id);

CREATE TABLE audit_logs (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  org_id bigint NOT NULL REFERENCES organisations (id) ON DELETE RESTRICT,
  actor_user_id bigint,
  project_id bigint,
  action text NOT NULL,
  entity_type text NOT NULL,
  entity_id bigint NOT NULL,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (org_id, actor_user_id)
    REFERENCES memberships (org_id, user_id)
    ON DELETE RESTRICT,
  FOREIGN KEY (org_id, project_id)
    REFERENCES projects (org_id, id)
    ON DELETE SET NULL (project_id)
);

CREATE INDEX audit_logs_org_id_created_at_idx ON audit_logs (org_id, created_at DESC);
CREATE INDEX audit_logs_actor_user_id_idx ON audit_logs (actor_user_id, org_id);
CREATE INDEX audit_logs_project_id_idx ON audit_logs (project_id, org_id);

-- Force RLS so non-superuser table owners cannot bypass tenant isolation; unset app.org_id fails closed.
ALTER TABLE organisations ENABLE ROW LEVEL SECURITY;
ALTER TABLE organisations FORCE ROW LEVEL SECURITY;
CREATE POLICY organisations_tenant_isolation ON organisations
  USING (id = NULLIF(current_setting('app.org_id', true), '')::bigint)
  WITH CHECK (id = NULLIF(current_setting('app.org_id', true), '')::bigint);

ALTER TABLE memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE memberships FORCE ROW LEVEL SECURITY;
CREATE POLICY memberships_tenant_isolation ON memberships
  USING (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint)
  WITH CHECK (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint);

ALTER TABLE invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE invitations FORCE ROW LEVEL SECURITY;
CREATE POLICY invitations_tenant_isolation ON invitations
  USING (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint)
  WITH CHECK (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint);

ALTER TABLE subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscriptions FORCE ROW LEVEL SECURITY;
CREATE POLICY subscriptions_tenant_isolation ON subscriptions
  USING (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint)
  WITH CHECK (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint);

ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE projects FORCE ROW LEVEL SECURITY;
CREATE POLICY projects_tenant_isolation ON projects
  USING (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint)
  WITH CHECK (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint);

ALTER TABLE project_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE project_tasks FORCE ROW LEVEL SECURITY;
CREATE POLICY project_tasks_tenant_isolation ON project_tasks
  USING (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint)
  WITH CHECK (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint);

-- Audit logs allow tenant reads and inserts only, denying updates and deletes for app roles.
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs FORCE ROW LEVEL SECURITY;
CREATE POLICY audit_logs_tenant_select ON audit_logs
  FOR SELECT
  USING (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint);
CREATE POLICY audit_logs_tenant_insert ON audit_logs
  FOR INSERT
  WITH CHECK (org_id = NULLIF(current_setting('app.org_id', true), '')::bigint);

# SaaS Multi-Tenant

Fits B2B software apps where multiple customer organisations share one database with strict tenant isolation, team roles, billing plans, and an audit trail.

## Diagram

```mermaid
erDiagram
    plans {
        bigint id PK
        text code UK
        text billing_interval
        bigint price_cents
        char currency
        integer seat_limit
    }
    organisations {
        bigint id PK
        text slug UK
        text name
        text status
    }
    users {
        bigint id PK
        text email UK
        text full_name
        text status
    }
    memberships {
        bigint id PK
        bigint org_id FK
        bigint user_id FK
        text role
        text status
    }
    invitations {
        bigint id PK
        bigint org_id FK
        text email
        bigint invited_by_user_id FK
        text status
        timestamptz expires_at
    }
    subscriptions {
        bigint id PK
        bigint org_id FK
        bigint plan_id FK
        text status
        bigint price_cents
        char currency
    }
    projects {
        bigint id PK
        bigint org_id FK
        text slug
        bigint owner_user_id FK
        text status
    }
    project_tasks {
        bigint id PK
        bigint org_id FK
        bigint project_id FK
        bigint assignee_user_id FK
        text status
    }
    audit_logs {
        bigint id PK
        bigint org_id FK
        bigint actor_user_id FK
        bigint project_id FK
        text action
        timestamptz created_at
    }

    organisations ||--o{ memberships : has
    users ||--o{ memberships : holds
    organisations ||--o{ invitations : sends
    memberships ||--o{ invitations : invites
    organisations ||--o{ subscriptions : pays
    plans ||--o{ subscriptions : defines
    organisations ||--o{ projects : owns
    memberships ||--o{ projects : leads
    projects ||--o{ project_tasks : tracks
    memberships ||--o{ project_tasks : assigned_to
    organisations ||--o{ audit_logs : records
    memberships ||--o{ audit_logs : acts_in
    projects ||--o{ audit_logs : scoped_to
```

## Rules the database keeps

- Every tenant-scoped table enforces Row Level Security with `FORCE ROW LEVEL SECURITY`, checking `org_id = NULLIF(current_setting('app.org_id', true), '')::bigint` so missing or empty settings fail closed.
- Composite foreign keys referencing `memberships (org_id, user_id)` and `projects (org_id, id)` prevent any project, task, invitation, or audit log from pointing to a user or project in another organisation.
- Removing a membership clears only `project_tasks.assignee_user_id` via `ON DELETE SET NULL (assignee_user_id)` while preserving `org_id`.
- Each organisation can hold at most one open subscription (`trialing`, `active`, or `past_due`), while keeping historical cancelled rows.
- Each organisation can have at most one pending invitation per lowercase email address, and every invitation expires after it is created.
- Accepted invitations require `accepted_at`, cancelled subscriptions require `cancelled_at`, and non-accepted or non-cancelled rows must leave those timestamps NULL.
- Audit log RLS policies allow only `SELECT` and `INSERT` for application roles, preventing updates or deletes.

## Design decisions

- **Pair composite foreign keys with Row Level Security**: RLS filters queries per session, while composite foreign keys stop cross-tenant references even when a background job or superuser writes across tenants. Drop composite foreign keys only if you isolate tenants in separate databases instead of shared tables.
- **Fail closed with `NULLIF(current_setting('app.org_id', true), '')::bigint`**: Returning NULL when `app.org_id` is unset or reset to an empty string ensures no rows leak if application code forgets `SET LOCAL app.org_id`. Never fall back to a default tenant id inside an RLS policy.
- **Snapshot `price_cents` and `currency` on `subscriptions`**: Copying the plan price onto each subscription preserves grandfathered pricing when a plan's price changes later. Read the price directly from `plans` only if price edits should immediately affect all existing customers.
- **Keep `users` global outside RLS**: One person can belong to several organisations with different roles via `memberships` and switch workspaces without creating duplicate logins. The policies do not cover `users`, so the app must always reach people through `memberships`, never by listing `users`. Scope `users` per `org_id` instead if every tenant requires completely separate accounts and identity providers.
- **Keep `audit_logs` on `ON DELETE RESTRICT` for organisations**: Deleting an organisation cannot silently wipe its compliance trail. Switch to `ON DELETE CASCADE` only if your privacy policy requires hard-deleting all logs when an account closes.

## When it grows

- **Partition `audit_logs` by month**: When `audit_logs` grows past tens of millions of rows and retention deletes cause bloat, convert it to a monthly range-partitioned table on `created_at` so old months can be dropped cleanly.
- **Add seat-limit enforcement in the database**: When concurrent invite acceptances risk exceeding `plans.seat_limit`, lock the `organisations` row during membership creation or enforce the cap in a trigger.
- **Move very large tenants to dedicated clusters**: When one enterprise customer drives noisy-neighbor I/O or needs data residency in another region, route that `org_id` to a separate PostgreSQL instance while keeping the same schema.

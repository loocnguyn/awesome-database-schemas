# Appointments

Fits salons, clinics, repair desks, and consulting shops where customers book time slots with specific staff members.

## Diagram

```mermaid
erDiagram
    locations ||--o{ staff_members : "employs"
    locations ||--o{ bookings : "hosts"
    staff_members ||--o{ staff_services : "offers"
    services ||--o{ staff_services : "performed_by"
    staff_members ||--o{ working_hours : "works"
    staff_members ||--o{ time_off_blocks : "takes"
    staff_members ||--o{ bookings : "handles"
    customers ||--o{ bookings : "books"
    services ||--o{ bookings : "scheduled_for"
    bookings ||--o{ booking_payments : "paid_by"

    locations {
        bigint id PK
        text slug UK
        text name
        text timezone
        boolean is_active
    }

    staff_members {
        bigint id PK
        bigint location_id FK
        text email UK
        text full_name
        text role
    }

    customers {
        bigint id PK
        text email UK
        text full_name
        text phone
    }

    services {
        bigint id PK
        text slug UK
        text name
        integer duration_minutes
        bigint price_cents
        char currency
    }

    staff_services {
        bigint id PK
        bigint staff_member_id FK
        bigint service_id FK
        timestamptz created_at
    }

    working_hours {
        bigint id PK
        bigint staff_member_id FK
        smallint day_of_week
        time start_time
        time end_time
    }

    time_off_blocks {
        bigint id PK
        bigint staff_member_id FK
        timestamptz starts_at
        timestamptz ends_at
        text reason
    }

    bookings {
        bigint id PK
        text booking_code UK
        bigint location_id FK
        bigint staff_member_id FK
        bigint customer_id FK
        bigint service_id FK
    }

    booking_payments {
        bigint id PK
        bigint booking_id FK
        bigint amount_cents
        char currency
        text status
    }
```

## Rules the database keeps

- One staff member cannot have two active (`pending` or `confirmed`) bookings that overlap in time, enforced by a partial GiST exclusion constraint.
- Back-to-back bookings are allowed because booking ranges are half-open (`[starts_at, ends_at)`).
- One staff member cannot have two overlapping time off blocks.
- A booking can only pair a staff member with a service listed in `staff_services`, enforced by a composite foreign key.
- Cancelled bookings must have a `cancelled_at` timestamp, and non-cancelled bookings must keep `cancelled_at` null.
- Every booking, working hour shift, and time off block must end strictly after it starts.
- Each booking can have at most one `captured` payment while still allowing earlier failed attempts or later refunded records.
- Captured and refunded payments must record `paid_at`; pending and failed payments must leave `paid_at` null.
- Deleting a location, staff member, customer, service, or booking with dependent bookings or payments is blocked by `ON DELETE RESTRICT`.

## Design decisions

- **Exclusion constraint on `bookings` instead of application locks**: Checking overlaps in app code fails under concurrent requests unless you serialize writes. Putting `EXCLUDE USING gist` on `(staff_member_id, tstzrange(starts_at, ends_at, '[)'))` makes double booking impossible even across multiple app servers. Choose application-managed capacity counts instead when a single staff member runs group classes with several seats per slot.
- **Composite foreign key from `bookings` to `staff_services`**: Referencing `(staff_member_id, service_id)` stops the app from accidentally booking someone for a service they are not trained to perform. Choose separate foreign keys only if you want to delete `staff_services` rows freely without keeping historical links or adding an `is_active` flag to `staff_services`.
- **Snapshot `price_cents` and `currency` on `bookings`**: Copying the service price at booking time keeps past receipts accurate when service prices change later. Choose a live join to `services` only if your business always charges the price on the day of the appointment.
- **Weekly `working_hours` with `time` columns plus `locations.timezone`**: Recurring shifts stay compact and allow split shifts on the same day. Choose concrete shift rows with `timestamptz` ranges instead when staff schedules change every week rather than repeating.
- **Separate `booking_payments` table with a partial unique index**: Keeping one row per payment attempt preserves failed charges and refunds while blocking duplicate captures. Choose a single payment status column on `bookings` if you never store payment history or split deposits.

## When it grows

- **Support multi-resource bookings**: When appointments require both a staff member and a physical room or machine, add a `resources` table and a `booking_resources` table with its own exclusion constraint on `(resource_id, tstzrange)`.
- **Precompute daily availability slots**: When the booking widget scans `working_hours`, `time_off_blocks`, and `bookings` thousands of times per minute, cache open slots per staff member per day and invalidate on booking or time off writes.
- **Partition `bookings` by `starts_at`**: When the bookings table passes tens of millions of historical rows and the GiST index no longer fits in memory, archive old completed rows or partition by year and month.

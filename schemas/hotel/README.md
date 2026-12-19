# Hotel

Fits boutique hotels, lodges, and multi-property hospitality apps managing room inventory, nightly pricing, reservations, stays, and guest billing.

## Diagram

```mermaid
erDiagram
    properties ||--o{ room_types : "defines"
    properties ||--o{ rooms : "contains"
    room_types ||--o{ rooms : "classifies"
    room_types ||--o{ nightly_rates : "priced_by"
    rooms ||--o{ reservations : "booked_in"
    guests ||--o{ reservations : "makes"
    reservations ||--o| stays : "becomes"
    rooms ||--o{ stays : "occupied_during"
    stays ||--o{ stay_guests : "registers"
    guests ||--o{ stay_guests : "stays_as"
    reservations ||--o{ invoices : "billed_by"
    invoices ||--o{ invoice_items : "details"

    properties {
        bigint id PK
        text code UK
        text name
        text timezone
    }

    room_types {
        bigint id PK
        bigint property_id FK
        text code
        smallint max_guests
        bigint base_rate_cents
        char currency
    }

    rooms {
        bigint id PK
        bigint property_id FK
        bigint room_type_id FK
        text room_number
        text housekeeping_status
    }

    nightly_rates {
        bigint id PK
        bigint room_type_id FK
        date stay_date
        bigint rate_cents
        char currency
    }

    guests {
        bigint id PK
        text email UK
        text full_name
        text document_number
    }

    reservations {
        bigint id PK
        text confirmation_code UK
        bigint room_id FK
        bigint guest_id FK
        date check_in_date
        date check_out_date
    }

    stays {
        bigint id PK
        bigint reservation_id FK
        bigint room_id FK
        timestamptz checked_in_at
        timestamptz checked_out_at
    }

    stay_guests {
        bigint id PK
        bigint stay_id FK
        bigint guest_id FK
        boolean is_primary
    }

    invoices {
        bigint id PK
        text invoice_number UK
        bigint reservation_id FK
        text status
        bigint total_cents
        char currency
    }

    invoice_items {
        bigint id PK
        bigint invoice_id FK
        text item_type
        integer quantity
        bigint line_total_cents
        char currency
    }
```

## Rules the database keeps

- One room cannot have two overlapping `confirmed` or `checked_in` reservations, enforced by a partial GiST exclusion constraint on half-open date ranges (`[check_in_date, check_out_date)`).
- Checkout day and next check-in day can be the same date because the date range excludes `check_out_date`.
- A physical room can have at most one open stay (`checked_out_at IS NULL`) at a time.
- A room can only use a room type that belongs to the same property, enforced by a composite foreign key.
- Every stay can register each guest once and mark at most one primary guest.
- A reservation can have at most one non-void invoice, allowing voiding and reissuing without duplicate bills.
- Invoice totals must equal `subtotal_cents + tax_cents`, paid invoices must record `paid_at`, and issued or paid invoices must record `issued_at`.
- Invoice items must satisfy `line_total_cents = quantity * unit_price_cents`, with negative prices required for `discount` items and non-negative prices for all other item types.
- Cancelled reservations must record `cancelled_at`, and active reservations must leave `cancelled_at` null.

## Design decisions

- **Assign a specific `room_id` on `reservations`**: Putting `room_id` on `reservations` lets a single exclusion constraint prevent double booking at the database layer. Choose booking by `room_type_id` with an inventory counter per date instead if you operate large hotels that overbook room types and assign room numbers only at check-in.
- **Separate `stays` from `reservations`**: A reservation records planned dates and quoted price, while a stay records actual check-in and check-out timestamps, keycards, and registered companions. Merge them into one table only for simple rentals that never track actual arrival times or companion guests.
- **Per-date overrides in `nightly_rates` plus `room_types.base_rate_cents`**: Storing only dates that differ from the base rate keeps the table small while supporting weekend and holiday pricing. Switch to rate plans with seasonal rules if you sell many packages like refundable, non-refundable, and breakfast-included tiers.
- **Void-and-reissue billing via partial unique index on `invoices`**: Accounting workflows forbid editing or deleting issued invoices, so marking an invoice `void` and creating a new one preserves a clean audit trail. Add a separate `credit_notes` table when tax rules require formal credit documents rather than voiding.
- **Store `check_in_date` and `check_out_date` as `date` instead of `timestamptz`**: Hotel stays are counted in calendar nights in the property's local timezone, while exact arrival and departure moments live in `stays` as `timestamptz`. Use `timestamptz` on reservations only for hourly micro-stays.

## When it grows

- **Move to room-type inventory allocation**: When front-desk staff regularly need to swap rooms before arrival or sell rooms without pre-assigning a room number, add a `room_type_inventory` table keyed by `(room_type_id, stay_date)` and assign `room_id` at check-in.
- **Split payments from invoices**: When guests pay with a deposit at booking, a second card at check-in, and corporate billing at checkout, add a `payments` table referencing `invoices` so one invoice can track partial payments and refunds.
- **Add rate plans and cancellation policies**: When you list on online travel agencies with multiple rate codes per room type, add a `rate_plans` table between `room_types` and `nightly_rates`.

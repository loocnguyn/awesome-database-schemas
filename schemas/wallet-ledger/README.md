# Wallet and ledger

For apps that keep money or points for their users: wallets, marketplaces, prepaid cards and game credits.

## Diagram

```mermaid
erDiagram
  customers ||--o{ accounts : owns
  currencies ||--o{ accounts : "is used by"
  currencies ||--o{ transfers : "is used by"
  idempotency_keys ||--o| transfers : makes
  transfers ||--|{ entries : "is made of"
  transfers |o--o{ transfers : refunds
  accounts ||--o{ entries : has
  accounts ||--o{ holds : has
  transfers |o--o| holds : captures
  accounts ||--o{ statements : has
  customers {
    bigint id PK
    text email UK
    text full_name
  }
  currencies {
    char code PK
    smallint minor_digits
  }
  accounts {
    bigint id PK
    bigint customer_id FK
    text kind
    char currency FK
    bigint balance_cents
    bigint held_cents
  }
  idempotency_keys {
    text key PK
    text request_hash
  }
  transfers {
    bigint id PK
    text idempotency_key FK
    text kind
    char currency FK
    bigint refund_of_id FK
  }
  entries {
    bigint id PK
    bigint transfer_id FK
    bigint account_id FK
    bigint amount_cents
  }
  holds {
    bigint id PK
    bigint account_id FK
    bigint amount_cents
    text status
    timestamptz expires_at
  }
  statements {
    bigint id PK
    bigint account_id FK
    date month
    bigint closing_balance_cents
  }
```

## Rules the database keeps

- The entries of a transfer add up to zero, so money never appears or disappears.
- A wallet cannot spend more than its balance minus the held money.
- The same idempotency key can make only one transfer.
- An entry has the same currency as its transfer and its account.
- Transfers and entries cannot be edited or deleted.
- A finished hold cannot be reopened, and only an active account can move money.

## Design decisions

- **Two entries or more for every transfer.** You can always answer where money came from. For simple loyalty points that are never paid out, one table of changes is enough.
- **The balance is stored on the account, and a trigger keeps it right.** Reading a balance is one row, and the row lock stops two payments from spending the same money. The audit query compares it with the entries.
- **System accounts for the bank and the fees.** A deposit moves money from `bank-usd` to a wallet, so even money from outside has two sides.
- **A mistake is fixed with a refund, never an edit.** The history stays true, which accounting and support both need.
- **Amounts are whole numbers in the smallest unit.** `minor_digits` says how to show them: 2 for dollars, 0 for dong.
- **The idempotency key is required.** A phone that loses its connection sends the request again, and the second one must not pay twice.

## When it grows

- **Many transfers wait on one system account:** split it into several, such as `fees-usd-1` to `fees-usd-8`, and add them up when you read.
- **Entries reach hundreds of millions of rows:** partition them by month and read old months from `statements`.
- **You exchange currencies:** use two transfers through an exchange account in each currency, linked by one exchange row that keeps the rate.

This shows how to store money correctly. Holding real money for other people is also regulated in most countries, so ask a professional first.

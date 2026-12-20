# Awesome Database Schemas

Ten PostgreSQL database designs for common apps. Each one has a diagram, tables you can run, sample data, the queries the app needs, and the reasons behind the design.

Every schema is tested on a real PostgreSQL server on each change, including attempts to write bad data that the database must refuse.

**Read them on the website, with diagrams you can click: https://loocnguyn.github.io/awesome-database-schemas/**

## Schemas

| Schema | Tables | The hard part it solves |
| :-- | --: | :-- |
| [Online shop](schemas/ecommerce/) | 12 | Orders keep the price paid, one captured payment per order, reviews by buyers only |
| [Appointments](schemas/appointments/) | 9 | One person can never be booked twice at the same time |
| [Hotel](schemas/hotel/) | 10 | No double booking, and one guest can arrive the day another leaves |
| [Food delivery](schemas/food-delivery/) | 11 | Dishes with options, one active delivery per courier |
| [Inventory](schemas/inventory/) | 9 | Stock history that cannot be edited, stock never below zero |
| [Wallet and ledger](schemas/wallet-ledger/) | 8 | Money never appears or disappears, a repeated request never pays twice |
| [Chat](schemas/chat/) | 9 | One direct chat per pair of people, only members can write |
| [Social network](schemas/social/) | 10 | Follows, comments, hashtags and notifications that always match their post |
| [Course management](schemas/course-management/) | 11 | No teacher or room in two classes at once |
| [SaaS with many customers](schemas/saas-multi-tenant/) | 9 | One company can never see or touch the data of another |

## Use one

Open the folder of the schema and copy what you need, or load it into an empty database:

```sh
createdb shop
psql -d shop -v ON_ERROR_STOP=1 -f schemas/ecommerce/schema.sql -f schemas/ecommerce/seed.sql
```

| File | What it holds |
| :-- | :-- |
| `README.md` | Diagram, rules, design decisions, and what to change when the app grows |
| `schema.sql` | Tables, constraints and indexes |
| `seed.sql` | A little sample data |
| `queries.sql` | The queries the main screens need |
| `checks.sql` | Bad data that the database must refuse |

The schemas are starting points. Remove the tables you do not need before you add new ones.

## Choices they all share

- **Rules live in the database.** Code has bugs and two requests can arrive at once. A constraint holds in both cases.
- **Money is a whole number of cents with its currency.** Floating point numbers lose cents.
- **Moments are `timestamptz`.** A plain `timestamp` does not say which moment it means.
- **Orders copy the price.** Changing a product today must not change a receipt from last year.
- **Statuses are text with a check.** Adding a value is one small migration, and the data stays readable.
- **Foreign keys have an index.** PostgreSQL does not create one for you, and deletes and joins get slow without it.

They need PostgreSQL 16 or newer. Other databases need changes, mostly where a schema uses `EXCLUDE`, partial indexes or row level security.

## Run the tests

With a PostgreSQL server running and `PGHOST`, `PGUSER` and `PGPASSWORD` set:

```sh
bash tools/test.sh
```

It creates a temporary database for each schema and deletes it afterwards.

## Build the website

```sh
node tools/build.mjs
```

It reads the files in `schemas/` and writes `dist/`. It stops when a diagram and its tables do not match.

## Contributing

New schemas and fixes are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md).

Everything here is [CC0](LICENSE): use it in any project, with no credit needed.

More lists: [architecture, security and performance](https://github.com/loocnguyn/awesome-architecture-security-performance), [game architecture](https://github.com/loocnguyn/awesome-game-architecture).

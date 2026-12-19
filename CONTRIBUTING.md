# Contributing

A new schema fits when it is for a common kind of app and solves at least one hard problem the others do not.

1. Make a folder in `schemas/` with the same five files as the others.
2. Keep it between 8 and 14 tables. Put the rules in constraints, not only in the README.
3. Add at least four tests to `checks.sql`, each one a write that the database must refuse.
4. Run `bash tools/test.sh`. It also fails when a table is empty, a query returns nothing, a foreign key has no index, or a table is missing from the diagram.
5. Add a row to the table in the main README.

Use invented people and `example.com` addresses in the sample data.

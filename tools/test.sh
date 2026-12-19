#!/usr/bin/env bash
# Builds every schema in its own empty database, loads the sample data, runs the queries,
# and proves that the bad data in checks.sql is refused.
# Needs a PostgreSQL server: the usual PGHOST, PGUSER and PGPASSWORD variables are used.
set -uo pipefail
cd "$(dirname "$0")/.."
failed=0
for dir in schemas/*/; do
  name=$(basename "$dir"); db="schema_test_${name//-/_}"; problems=""
  psql -qX -d postgres -c "DROP DATABASE IF EXISTS $db" -c "CREATE DATABASE $db" >/dev/null 2>&1 || { echo "cannot create $db"; exit 1; }
  for file in schema seed checks; do
    out=$(psql -qX -v ON_ERROR_STOP=1 -d "$db" -f "$dir$file.sql" 2>&1 >/dev/null) || problems+="$file.sql: $out"$'\n'
  done
  # FETCH_COUNT stays off so every query prints its "(n rows)" line
  out=$(psql -X -v ON_ERROR_STOP=1 -d "$db" -f "${dir}queries.sql" 2>&1) || problems+="queries.sql: $(grep -m3 -E 'ERROR|DETAIL|HINT' <<<"$out")"$'\n'
  grep -q '^(0 rows)' <<<"$out" && problems+="queries.sql: a query returns no rows"$'\n'
  tables=$(psql -qXAt -d "$db" -c "SELECT relname FROM pg_class WHERE relkind IN ('r','p') AND relnamespace = 'public'::regnamespace AND NOT relispartition ORDER BY 1" | tr -d '\r')
  diagram=$(sed -n '/```mermaid/,/```$/p' "${dir}README.md" | tr 'A-Z' 'a-z')
  for table in $tables; do
    [ "$(psql -qXAt -d "$db" -c "SELECT EXISTS (SELECT 1 FROM $table)")" = t ] || problems+="seed.sql: $table is empty"$'\n'
    grep -qw "$table" <<<"$diagram" || problems+="README.md: $table is missing from the diagram"$'\n'
  done
  missing=$(psql -qXAt -d "$db" <<'SQL'
SELECT c.conrelid::regclass || ' (' || string_agg(a.attname, ', ' ORDER BY k.n) || ')'
FROM pg_constraint c
CROSS JOIN LATERAL unnest(c.conkey) WITH ORDINALITY k(col, n)
JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = k.col
WHERE c.contype = 'f'
  AND NOT EXISTS (SELECT 1 FROM pg_index i WHERE i.indrelid = c.conrelid AND i.indkey[0] = ANY (c.conkey))
GROUP BY c.oid, c.conrelid;
SQL
)
  [ -n "$missing" ] && problems+="schema.sql: foreign key without an index: $missing"$'\n'
  if [ -n "$problems" ]; then failed=1; printf 'FAIL %s\n%s\n' "$name" "$problems"
  else printf 'ok   %-20s %2d tables, %d queries, %d bad writes refused\n' "$name" "$(wc -w <<<"$tables")" "$(grep -c '^([0-9]* row' <<<"$(psql -X -d "$db" -f "${dir}queries.sql" 2>&1)")" "$(grep -c '^DO ' "${dir}checks.sql")"; fi
  psql -qX -d postgres -c "DROP DATABASE $db" >/dev/null
done
exit $failed

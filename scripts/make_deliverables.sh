#!/usr/bin/env bash
# Build the database deliverables into dist/ (owner: Finch).
#   dist/<group>_ddl_and_procedures.zip  schema, CHECK constraints and every stored program
#   dist/<group>_backup.sql              full mysqldump of mbta_delays (data, routines, triggers)
# Run from the repo root once every table is loaded:   GROUP=group07 scripts/make_deliverables.sh
set -euo pipefail

GROUP="${GROUP:-groupXX}"
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
export MYSQL_PWD="$DB_PASSWORD"          # keeps the password off the command line
DB="${DB_NAME:-mbta_delays}"
mkdir -p dist

# 1. DDL + stored programs, numbered in the order they must be run
STAGE="$(mktemp -d)"
cp sql/mbta_schema.sql "$STAGE/1_schema.sql"
cp sql/mbta_checks.sql "$STAGE/2_check_constraints.sql"
n=3
for f in sql/procedures/*.sql sql/queries/*procedure*.sql; do
    [ -e "$f" ] || continue
    cp "$f" "$STAGE/${n}_$(basename "$f")"
    n=$((n + 1))
done
cat > "$STAGE/README.txt" <<EOF
Run the files in number order in MySQL 8 (for example: mysql -u <user> -p < 1_schema.sql).
1_schema.sql creates the mbta_delays database and its 14 tables.
2_check_constraints.sql adds CHECK constraints. Files 3 and up create the stored procedures and triggers.
The data itself is in ${GROUP}_backup.sql.
EOF
rm -f "dist/${GROUP}_ddl_and_procedures.zip"
(cd "$STAGE" && zip -q "$OLDPWD/dist/${GROUP}_ddl_and_procedures.zip" ./*)
rm -rf "$STAGE"
echo "Wrote dist/${GROUP}_ddl_and_procedures.zip:"
unzip -l "dist/${GROUP}_ddl_and_procedures.zip" | awk 'NR>3 && $4 {print "   ", $4}'

# 2. Full backup: schema, data, procedures and triggers
mysqldump -h "$DB_HOST" -u "$DB_USER" --single-transaction --routines --triggers \
          --databases "$DB" > "dist/${GROUP}_backup.sql"
echo "Wrote dist/${GROUP}_backup.sql ($(du -h "dist/${GROUP}_backup.sql" | cut -f1))"

# 3. Row counts, to check that nothing is missing before submitting
mysql -h "$DB_HOST" -u "$DB_USER" "$DB" -e "
SELECT 'line' t, COUNT(*) n FROM line UNION ALL SELECT 'station', COUNT(*) FROM station
UNION ALL SELECT 'line_station', COUNT(*) FROM line_station UNION ALL SELECT 'direction', COUNT(*) FROM direction
UNION ALL SELECT 'service_date', COUNT(*) FROM service_date UNION ALL SELECT 'time_period', COUNT(*) FROM time_period
UNION ALL SELECT 'weather_daily', COUNT(*) FROM weather_daily UNION ALL SELECT 'performance_hourly', COUNT(*) FROM performance_hourly
UNION ALL SELECT 'ridership_hourly', COUNT(*) FROM ridership_hourly UNION ALL SELECT 'alert_cause', COUNT(*) FROM alert_cause
UNION ALL SELECT 'alert', COUNT(*) FROM alert UNION ALL SELECT 'alert_line_station', COUNT(*) FROM alert_line_station
UNION ALL SELECT 'slow_zone', COUNT(*) FROM slow_zone UNION ALL SELECT 'slow_zone_detail', COUNT(*) FROM slow_zone_detail;"

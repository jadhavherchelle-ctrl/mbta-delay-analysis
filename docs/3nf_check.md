# 3NF check: `mbta_delays` schema (14 tables)

Checked by Finch (database lead), Dec 5. The functional dependencies (FDs) were checked against
the schema in `sql/mbta_schema.sql`. Where data was loaded, they were also tested against the
data in MySQL (queries at the bottom).

**Result:** all 14 tables are in 3NF. The two transitive dependencies the check found were fixed
on Dec 5 by turning the dependent columns into generated (computed) columns, as described below.
One check is still open: `slow_zone_detail` must be confirmed once slow zones are loaded
(check 3 at the bottom).

## How each normal form was checked
- **1NF:** every column holds one value (no lists, no repeating groups), and every table has a primary key.
- **2NF:** in tables with a composite key, every non-key column depends on the *whole* key, not just part of it.
- **3NF:** no non-key column depends on another non-key column (no transitive dependencies).
  A column that depends on a *candidate* key (for example a unique name) does not break 3NF.

## Table by table

| Table | Key | Non-key columns depend on | 2NF | 3NF |
|---|---|---|---|---|
| `line` | `line_id` | `line_name`, `line_color`: the line. `line_name` is also unique (a candidate key), so `line_name → line_color` is allowed. | ✓ (single key) | ✓ |
| `station` | `station_id` | `station_name`, `latitude`, `longitude`: the station | ✓ | ✓ |
| `line_station` | (`line_id`, `station_id`) | `stop_order`: the position of *that* station on *that* line. Park Street has a different position on Red and Green, so it needs both. | ✓ | ✓ |
| `direction` | (`line_id`, `direction_id`) | `direction_name`, `destination`: direction 0 on Red ≠ direction 0 on Green-B | ✓ | ✓ |
| `service_date` | `service_date` | `year`, `month`, `day_of_week`, `is_holiday`: the date. **`is_weekend` follows from `day_of_week`** (fixed, see below) | ✓ | ✓ after fix |
| `time_period` | `hour_of_day` | `period_name`: the hour. **`is_peak` follows from `period_name`** (fixed, see below) | ✓ | ✓ after fix |
| `weather_daily` | `service_date` | temperatures, precipitation, snow: the day's reading at Logan | ✓ | ✓ |
| `performance_hourly` | `perf_id` (surrogate); natural key (`service_date`, `hour_of_day`, `line_id`, `station_id`, `direction_id`) is `UNIQUE` | Every count and average describes one line, station and direction in one hour, so it needs the whole natural key | ✓ | ✓ |
| `ridership_hourly` | (`service_date`, `hour_of_day`, `station_id`) | `gated_entries`: needs all three | ✓ | ✓ |
| `alert_cause` | `cause_code` | `description`, `cause_category` | ✓ | ✓ |
| `alert` | `alert_id` | cause, effect, severity, times, text: the alert. The cause's category is in `alert_cause`, not repeated here | ✓ | ✓ |
| `alert_line_station` | (`alert_id`, `line_id`, `station_id`) | none (all-key table) | ✓ | ✓ |
| `slow_zone` | `slow_zone_id` | `line_id`, `direction_id`, `start_date`, `end_date`: the restriction | ✓ | ✓ |
| `slow_zone_detail` | `detail_id` (surrogate); natural key (`slow_zone_id`, `report_date`, `from_station_id`, `to_station_id`) is `UNIQUE` | `speed_limit_mph`, `distance_mi`, `restriction_status`: one stretch of one restriction on one date | ✓ | ✓ (see check 3 below) |

## The two problems found, and the fix
1. **`service_date`: `service_date → day_of_week → is_weekend`.** `is_weekend` is just `day_of_week >= 6`.
   If someone changed `day_of_week` but not `is_weekend`, the table would contradict itself (an update anomaly).
2. **`time_period`: `hour_of_day → period_name → is_peak`.** Every 'AM Peak' or 'PM Peak' hour is a peak
   hour, and no other hour is.

**Fix:** both are now MySQL *generated columns*:
```sql
is_weekend TINYINT(1) AS (day_of_week >= 6) VIRTUAL NOT NULL
is_peak    TINYINT(1) AS (period_name IN ('AM Peak', 'PM Peak')) VIRTUAL NOT NULL
```
MySQL computes them whenever they are read, so they are not stored separately and cannot
disagree with the column they come from. Queries that use them (Q2, Q3e) did not have to change.
Moving them into separate lookup tables would also have fixed this, but it would add two
tables and a join to every query that uses them, with no benefit to data integrity.

`year` and `month` also follow from `service_date`, but `service_date` *is* the key, so they
depend directly on the key and do not break 3NF.

## Design choices that support 3NF
- **Lines and stations are many-to-many**, so the link is its own table (`line_station`) instead
  of a list of lines inside `station`.
- **Alert causes are a lookup table** (`alert_cause`), so a cause's category is stored once,
  not on every alert.
- **Slow zones are split in two:** facts about the restriction (`slow_zone`: line, direction,
  dates) are stored once, and the daily status of each stretch is in `slow_zone_detail`.
  Otherwise the line and dates would repeat on every daily row.
- **Weather is its own table** (1 : 0..1 with `service_date`), not columns on `service_date`,
  because it comes from a different source and may be missing for a date.
- **The Green Line trunk is its own `line` row** (`Green-Trunk`). Slow zones on the track that
  B/C/D/E share are stored once, not copied onto four branches.

## Checks run against the data
```sql
-- 1. Each value on the left has exactly one value on the right (result: 1 for both = FD holds)
SELECT MAX(n) FROM (SELECT day_of_week, COUNT(DISTINCT is_weekend) n FROM service_date GROUP BY day_of_week) x;
SELECT MAX(n) FROM (SELECT period_name, COUNT(DISTINCT is_peak) n FROM time_period GROUP BY period_name) x;

-- 2. line_name and station_name are unique, so they are candidate keys (result: 1 for both)
SELECT MAX(n) FROM (SELECT line_name, COUNT(*) n FROM line GROUP BY line_name) x;
SELECT MAX(n) FROM (SELECT station_name, COUNT(*) n FROM station GROUP BY station_name) x;

-- 3. To run once slow zones are loaded: does a restriction cover more than one stretch?
--    If every row returns 1, the from/to stations depend on slow_zone_id alone, and they
--    should move up into slow_zone (a 2NF fix). If some return more than 1, the design is right.
SELECT slow_zone_id, COUNT(DISTINCT from_station_id, to_station_id) AS stretches
FROM slow_zone_detail GROUP BY slow_zone_id ORDER BY stretches DESC LIMIT 10;
```

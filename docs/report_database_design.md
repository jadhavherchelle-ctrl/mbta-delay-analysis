# Database Design

*(Report section — Finch. Figure: `docs/er_diagram.png`, also `.pdf`/`.svg`.)*

## Overview
The database, `mbta_delays` (MySQL 8), has 14 tables that cover Boston subway service from
January 1, 2024 to December 31, 2025. Most facts are recorded **per hour**, for one line,
station and direction, because hourly data is detailed enough to show rush-hour and
time-of-day patterns and small enough to load in full (4.27 million performance rows).
Weather is recorded per day, because that is how NOAA publishes it. The tables fall into
two groups:

- **Reference tables** (7) describe the subway and the calendar: `line`, `station`,
  `line_station`, `direction`, `service_date`, `time_period` and `weather_daily`.
- **Fact tables** (7) hold the measurements, and each points back to the reference tables:
  `performance_hourly` (LAMP train arrivals), `ridership_hourly` (gated station entries),
  `alert`, `alert_cause` and `alert_line_station` (service alerts), and `slow_zone` and
  `slow_zone_detail` (speed restrictions).

Every fact table joins to the others through the shared reference tables. For example,
Q3 compares delays with weather by joining `performance_hourly` and `weather_daily` on
`service_date`, and Q4 compares delays with ridership on date, hour and station.

**Figure X.** ER diagram of `mbta_delays`. Bold columns are primary keys, italic columns may be
NULL, and crow's-foot lines run from the referenced ("one") table to the referencing ("many")
table. Panel colors show which team member owns each group of tables.

## Key design decisions
1. **Lines are branches.** The Green Line is stored as four lines (`Green-B`, `Green-C`, `Green-D`,
   `Green-E`), matching the MBTA's own route IDs, because each branch has its own schedule and its
   own reliability. A fifth Green row, `Green-Trunk`, stands for the track the four branches share
   between Kenmore and the downtown stations. It is used only for slow zones on that shared track,
   which would otherwise have to be copied onto four branches and counted four times.
2. **`line_station` is checked by the database.** `performance_hourly` and `alert_line_station`
   reference the pair (`line_id`, `station_id`) in `line_station`, not `line` and `station`
   separately. The database therefore refuses a row that places a station on a line that does not
   serve it (for example Harvard on the Orange Line).
3. **Directions belong to a line.** Direction 0 means "south" on the Red Line but "west" on the Green
   Line, so `direction` is keyed on (`line_id`, `direction_id`), and fact tables reference the pair.
4. **The service day runs past midnight.** `time_period` has hours 0–27, as in the MBTA's
   schedules: a train at 1 a.m. Saturday belongs to Friday's service (hour 25), so late-night
   service is not split across two dates.
5. **Surrogate keys for large or repeated facts.** `performance_hourly` uses an auto-increment
   `perf_id` to keep the primary key and its index small. Its natural key (date, hour, line,
   station, direction) is enforced with a `UNIQUE` constraint, so duplicate rows are still
   impossible. `slow_zone_detail` follows the same pattern.
6. **Weather is a separate 1 : 0..1 table.** It comes from a different source (NOAA, Boston Logan
   Airport) and could be missing for some dates, so it is kept out of `service_date`.

## Data integrity
- **20 foreign keys** connect the tables. The performance loader checks each row against the
  reference tables before inserting it and lists any rows it had to skip (none of the 4.27 million
  were skipped).
- **CHECK constraints** (`sql/mbta_checks.sql`) enforce rules that keys cannot: direction is 0 or 1,
  hour is 0–27, a slow zone ends on or after it starts, speed limits are positive, and the hourly
  counts are consistent with each other (for example, measurable trips ≤ observed trips, and late plus
  early ≤ measurable).
- **Triggers** on `weather_daily` (`sql/procedures/weather_procedures.sql`) reject a weather row
  whose low is above its high, whose amounts are negative, or whose temperatures are implausible
  for Boston. The insert and update triggers share one validation procedure.

## Normalization
All 14 tables were checked for 3NF, table by table and against the loaded data
(`docs/3nf_check.md`). The check found two transitive dependencies: `is_weekend` follows from
`day_of_week`, and `is_peak` follows from `period_name`. Both are now **generated columns**:
MySQL computes them from the column they depend on, so they cannot contradict it, and queries
can still filter on them directly. Many-to-many relationships (lines and stations, alerts and the
places they affect) are resolved by link tables. Repeated descriptions (alert cause categories,
slow zone line and dates) are stored once in their own tables.

## Stored programs
- `weather_impact(line, min_snow_in)` compares long-gap rates on heavy-snow, lighter-snow, rain and
  dry days for one line, or for all lines if the line is NULL. It rejects unknown lines and
  non-positive thresholds.
- `weather_daily_before_insert` / `weather_daily_before_update` validate weather rows (see above).

## Data quality notes
- LAMP had no usable data for 21 of the 731 service days (for example Nov 8–11, 2024 and
  Dec 24–26, 2024), so performance covers 710 days. Weather and the calendar cover all 731.
- Fairbanks Street (`place-fbkst`, Green Line C) appears in LAMP but is no longer listed by the
  MBTA's stops API, so its name is set by hand and it has no coordinates.

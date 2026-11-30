# LAMP performance metrics (draft)

Source: MBTA LAMP files | Jan 2024 - Dec 2025

- One row = one train arriving at one platform.
- Keys (match sql/schema.sql): line = `route_id` (Red, Orange, Blue, Mattapan, Green-B/C/D/E), station = `parent_station`, direction = `direction_id`, hour = whole hours since service day start (0 to 27).
- Primary measure, headway: `headway_trunk_seconds` vs. `scheduled_headway_trunk`. Long gap = over 1.5x scheduled (group choice). Headways over 1 hour excluded.
- Secondary measure, delay: actual arrival (`stop_timestamp`, Boston time) minus `scheduled_arrival_time`. Excludes ADDED (unplanned) trips, each trip's first stop, and delays beyond plus or minus 1 hour.
- Hourly columns: `trips_observed`, `trips_added`, `trips_measurable`, `trips_late_5min`, `trips_early_5min`, `avg_delay_sec`, `headway_rows`, `avg_headway_sec`, `scheduled_headway_sec`, `trips_long_gap`. Remove `trips_scheduled` and `pct_on_time` from the schema.
- Finding: Orange (-350 s) and Red (+435 s) show large delay offsets even after excluding ADDED trips and first stops, so lines are compared by headway, not schedule delay.
- Open: cause of the offsets (test 3 more days), and hour convention shared with ridership.
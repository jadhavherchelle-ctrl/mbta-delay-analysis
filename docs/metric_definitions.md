# LAMP performance metrics

Source: MBTA LAMP daily subway on-time-performance files | Jan 2024 - Dec 2025

- One row in the daily files = one train arriving at one platform. We combine these into hourly rows in `performance_hourly`.
- Keys (match sql/mbta_schema.sql): line = `route_id` (Red, Orange, Blue, Mattapan, Green-B/C/D/E), station = `parent_station`, direction = `direction_id`, hour = clock hour 0 to 23, Boston time (same as the ridership data).
- Primary measure, headway: `headway_trunk_seconds` vs. `scheduled_headway_trunk`. Long gap = over 1.5x scheduled (group choice). Headways over 1 hour excluded.
- Secondary measure, delay: actual arrival (`stop_timestamp`, Boston time) minus `scheduled_arrival_time`. Excludes ADDED (unplanned) trips, each trip's first stop, and delays beyond plus or minus 1 hour.
- Hourly columns: `trips_observed`, `trips_added`, `trips_measurable`, `trips_late_5min`, `trips_early_5min`, `avg_delay_sec`, `headway_rows`, `avg_headway_sec`, `scheduled_headway_sec`, `trips_long_gap`.
- Finding 1: Orange (-350 s) and Red (+435 s) showed large delay offsets in our test sample, even after excluding ADDED trips and first stops. The offsets change from month to month, so lines are compared by headway, not schedule delay.
- Finding 2: the share of arrivals that could be matched to the schedule swings by month (for example Red 47.8% in July 2024 and Mattapan 37.5% in April 2025, query Q6b). Schedule delay is therefore always shown with the number of arrivals it rests on, and Red's late-5-minute rate (about 39% overall) should be read with caution.
- Closed: ADDED trips are not the cause of the offsets (tested and ruled out).
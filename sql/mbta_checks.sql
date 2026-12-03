-- Run AFTER mbta_schema.sql, in a query tab on your MySQL connection (not in the model import).
USE mbta_delays;

ALTER TABLE time_period
    ADD CONSTRAINT chk_tp_hour CHECK (hour_of_day BETWEEN 0 AND 27);

ALTER TABLE direction
    ADD CONSTRAINT chk_dir_direction CHECK (direction_id IN (0, 1));

ALTER TABLE performance_hourly
    ADD CONSTRAINT chk_perf_direction CHECK (direction_id IN (0, 1)),
    ADD CONSTRAINT chk_perf_measurable CHECK (trips_measurable <= trips_observed),
    ADD CONSTRAINT chk_perf_delay_split CHECK (trips_late_5min + trips_early_5min <= trips_measurable),
    ADD CONSTRAINT chk_perf_headway CHECK (headway_rows <= trips_observed AND trips_long_gap <= headway_rows),
    ADD CONSTRAINT chk_perf_added CHECK (trips_added <= trips_observed);

ALTER TABLE slow_zone
    ADD CONSTRAINT chk_sz_dates CHECK (end_date IS NULL OR end_date >= start_date);

ALTER TABLE slow_zone_detail
    ADD CONSTRAINT chk_szd_speed CHECK (speed_limit_mph > 0);

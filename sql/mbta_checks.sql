-- Run AFTER mbta_schema.sql, in a query tab on your MySQL connection (not in the model import).
USE mbta_delays;

ALTER TABLE time_period
    ADD CONSTRAINT chk_tp_hour CHECK (hour_of_day BETWEEN 0 AND 27);

ALTER TABLE direction
    ADD CONSTRAINT chk_dir_direction CHECK (direction_id IN (0, 1));

ALTER TABLE performance_hourly
    ADD CONSTRAINT chk_perf_direction CHECK (direction_id IN (0, 1)),
    ADD CONSTRAINT chk_perf_on_time   CHECK (pct_on_time BETWEEN 0 AND 100);

ALTER TABLE slow_zone
    ADD CONSTRAINT chk_sz_dates CHECK (end_date IS NULL OR end_date >= start_date);

ALTER TABLE slow_zone_detail
    ADD CONSTRAINT chk_szd_speed CHECK (speed_limit_mph > 0);

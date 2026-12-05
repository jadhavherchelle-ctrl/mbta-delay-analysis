-- The T Is Late (Again) - MBTA Subway Performance, Schedules, and Delays
-- CS3200 Research Analysis project - schema (MySQL 8), 14 tables
-- Grain: hourly summaries per line / station / direction; weather is daily.
-- Window: 2024-01-01 to 2025-12-31

DROP DATABASE IF EXISTS mbta_delays;
CREATE DATABASE mbta_delays;
USE mbta_delays;

-- =========================================================
-- Reference tables (owner: Finch)
-- =========================================================

-- One row per subway line or branch (Red, Orange, Blue, Green-B, Green-C, Green-D, Green-E, Mattapan),
-- plus Green-Trunk for the track the Green Line branches share (used by slow zones only)
CREATE TABLE line (
    line_id      VARCHAR(20)  PRIMARY KEY,          -- GTFS route_id, e.g. 'Red', 'Green-B'
    line_name    VARCHAR(50)  NOT NULL,
    line_color   VARCHAR(20)  NOT NULL               -- 'Red', 'Orange', 'Blue', 'Green'
);

-- One row per station (GTFS parent station, e.g. 'place-pktrm' = Park Street)
CREATE TABLE station (
    station_id   VARCHAR(30)  PRIMARY KEY,
    station_name VARCHAR(100) NOT NULL,
    latitude     DECIMAL(9,6),
    longitude    DECIMAL(9,6)
);

-- Many-to-many: a station can serve several lines (Park Street = Red + Green)
CREATE TABLE line_station (
    line_id      VARCHAR(20)  NOT NULL,
    station_id   VARCHAR(30)  NOT NULL,
    stop_order   SMALLINT,                           -- position along the line
    PRIMARY KEY (line_id, station_id),
    FOREIGN KEY (line_id)    REFERENCES line(line_id),
    FOREIGN KEY (station_id) REFERENCES station(station_id)
);

-- Named direction for each line (GTFS directions.txt), e.g. Red / 0 = 'South' toward Ashmont/Braintree
CREATE TABLE direction (
    line_id         VARCHAR(20)  NOT NULL,
    direction_id    TINYINT      NOT NULL,           -- 0 or 1, as in GTFS
    direction_name  VARCHAR(20)  NOT NULL,           -- e.g. 'South', 'North', 'East', 'West'
    destination     VARCHAR(100),                    -- e.g. 'Ashmont/Braintree'
    PRIMARY KEY (line_id, direction_id),
    FOREIGN KEY (line_id) REFERENCES line(line_id)
);

-- One row per service date (MBTA service day runs past midnight)
-- is_weekend is a generated (computed) column: it follows from day_of_week, so MySQL
-- derives it instead of storing it. This removes the transitive dependency
-- service_date -> day_of_week -> is_weekend that would otherwise break 3NF.
CREATE TABLE service_date (
    service_date DATE         PRIMARY KEY,
    year         SMALLINT     NOT NULL,
    month        TINYINT      NOT NULL,
    day_of_week  TINYINT      NOT NULL,              -- 1 = Monday ... 7 = Sunday
    is_weekend   TINYINT(1)   AS (day_of_week >= 6) VIRTUAL NOT NULL,
    is_holiday   TINYINT(1)   NOT NULL DEFAULT 0
);

-- One row per service hour (0-27; hours past 23 belong to the previous service day)
-- is_peak is generated from period_name for the same reason (hour_of_day -> period_name -> is_peak).
CREATE TABLE time_period (
    hour_of_day  TINYINT      PRIMARY KEY,
    period_name  VARCHAR(20)  NOT NULL,              -- e.g. 'Early', 'AM Peak', 'Midday', 'PM Peak', 'Evening', 'Late Night'
    is_peak      TINYINT(1)   AS (period_name IN ('AM Peak', 'PM Peak')) VIRTUAL NOT NULL
);

-- Daily Boston weather from NOAA (Logan Airport station); one row per date (1:1 with service_date)
CREATE TABLE weather_daily (
    service_date   DATE         PRIMARY KEY,
    temp_max_f     DECIMAL(5,1),
    temp_min_f     DECIMAL(5,1),
    precip_in      DECIMAL(5,2),
    snowfall_in    DECIMAL(5,2),
    snow_depth_in  DECIMAL(5,2),
    FOREIGN KEY (service_date) REFERENCES service_date(service_date)
);

-- =========================================================
-- Performance (owner: Santi)
-- =========================================================

-- Hourly performance summary built from LAMP; hourly counts and averages built from LAMP;
-- schedule delay excludes ADDED trips and each trip’s first stop
CREATE TABLE performance_hourly (
    perf_id                BIGINT       AUTO_INCREMENT PRIMARY KEY,
    service_date           DATE         NOT NULL,
    hour_of_day            TINYINT      NOT NULL,
    line_id                VARCHAR(20)  NOT NULL,
    station_id             VARCHAR(30)  NOT NULL,
    direction_id           TINYINT      NOT NULL,
    trips_observed         INT          NOT NULL,
    trips_added            INT          NOT NULL,
    trips_measurable       INT          NOT NULL,
    trips_late_5min        INT          NOT NULL,
    trips_early_5min       INT          NOT NULL,
    headway_rows           INT          NOT NULL,
    trips_long_gap         INT          NOT NULL,
    avg_headway_sec        DECIMAL(8,1),
    scheduled_headway_sec  DECIMAL(8,1),
    avg_delay_sec          DECIMAL(8,1),
    UNIQUE (service_date, hour_of_day, line_id, station_id, direction_id),
    FOREIGN KEY (service_date)          REFERENCES service_date(service_date),
    FOREIGN KEY (hour_of_day)           REFERENCES time_period(hour_of_day),
    FOREIGN KEY (line_id, station_id)   REFERENCES line_station(line_id, station_id),
    FOREIGN KEY (line_id, direction_id) REFERENCES direction(line_id, direction_id)
);

-- =========================================================
-- Ridership and alerts (owner: Herchelle)
-- =========================================================

-- Gated station entries, summed to the hour
CREATE TABLE ridership_hourly (
    service_date   DATE         NOT NULL,
    hour_of_day    TINYINT      NOT NULL,
    station_id     VARCHAR(30)  NOT NULL,
    gated_entries  INT          NOT NULL,
    PRIMARY KEY (service_date, hour_of_day, station_id),
    FOREIGN KEY (service_date) REFERENCES service_date(service_date),
    FOREIGN KEY (hour_of_day)  REFERENCES time_period(hour_of_day),
    FOREIGN KEY (station_id)   REFERENCES station(station_id)
);

-- Lookup of MBTA alert cause codes, grouped into broader categories for analysis
CREATE TABLE alert_cause (
    cause_code      VARCHAR(50)  PRIMARY KEY,        -- e.g. 'WEATHER', 'TECHNICAL_PROBLEM', 'POLICE_ACTIVITY'
    description     VARCHAR(200),
    cause_category  VARCHAR(30)  NOT NULL            -- e.g. 'Weather', 'Mechanical', 'Track', 'External', 'Unknown'
);

-- Service alerts from the MBTA alerts archive (lines/stations affected live in alert_line_station)
CREATE TABLE alert (
    alert_id       VARCHAR(50)  PRIMARY KEY,
    cause_code     VARCHAR(50),
    effect         VARCHAR(50),                      -- e.g. 'DELAY', 'SHUTTLE', 'SUSPENSION'
    severity       TINYINT,
    start_time     DATETIME     NOT NULL,
    end_time       DATETIME,
    header_text    VARCHAR(500),
    FOREIGN KEY (cause_code) REFERENCES alert_cause(cause_code)
);

-- Which line/station pairs each alert affects (one alert can cover several)
CREATE TABLE alert_line_station (
    alert_id     VARCHAR(50)  NOT NULL,
    line_id      VARCHAR(20)  NOT NULL,
    station_id   VARCHAR(30)  NOT NULL,
    PRIMARY KEY (alert_id, line_id, station_id),
    FOREIGN KEY (alert_id)            REFERENCES alert(alert_id),
    FOREIGN KEY (line_id, station_id) REFERENCES line_station(line_id, station_id)
);

-- =========================================================
-- Slow zones (owner: Arnav)
-- =========================================================

-- One row per speed restriction: which line/direction and when it was in effect
CREATE TABLE slow_zone (
    slow_zone_id   INT          AUTO_INCREMENT PRIMARY KEY,
    line_id        VARCHAR(20)  NOT NULL,
    direction_id   TINYINT,
    start_date     DATE         NOT NULL,
    end_date       DATE,                             -- NULL = still active
    FOREIGN KEY (line_id)               REFERENCES line(line_id),
    FOREIGN KEY (line_id, direction_id) REFERENCES direction(line_id, direction_id)
);

-- Location-level detail: a slow zone can cover several stretches of track,
-- each with its own speed limit, length and status on a given date
CREATE TABLE slow_zone_detail (
    detail_id           INT           AUTO_INCREMENT PRIMARY KEY,
    slow_zone_id        INT           NOT NULL,
    report_date         DATE          NOT NULL,
    from_station_id     VARCHAR(30)   NOT NULL,
    to_station_id       VARCHAR(30)   NOT NULL,
    speed_limit_mph     SMALLINT,
    distance_mi         DECIMAL(6,2),
    restriction_status  VARCHAR(30),                 -- e.g. 'Active', 'Cleared'
    UNIQUE (slow_zone_id, report_date, from_station_id, to_station_id),
    FOREIGN KEY (slow_zone_id)    REFERENCES slow_zone(slow_zone_id),
    FOREIGN KEY (report_date)     REFERENCES service_date(service_date),
    FOREIGN KEY (from_station_id) REFERENCES station(station_id),
    FOREIGN KEY (to_station_id)   REFERENCES station(station_id)
);

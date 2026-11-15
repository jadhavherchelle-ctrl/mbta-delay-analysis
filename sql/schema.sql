-- DRAFT schema: adjust columns once you inspect the real LAMP / GTFS / Open Data files.
CREATE DATABASE IF NOT EXISTS mbta;
USE mbta;

CREATE TABLE IF NOT EXISTS line (
    line_id      VARCHAR(20) PRIMARY KEY,      -- e.g. Red, Orange, Blue, Green-B
    line_name    VARCHAR(50) NOT NULL
);

CREATE TABLE IF NOT EXISTS station (
    stop_id      VARCHAR(30) PRIMARY KEY,      -- GTFS stop_id; links MBTA datasets
    stop_name    VARCHAR(100) NOT NULL,
    line_id      VARCHAR(20),
    FOREIGN KEY (line_id) REFERENCES line(line_id)
);

CREATE TABLE IF NOT EXISTS weather_daily (
    service_date DATE PRIMARY KEY,             -- links weather to MBTA data
    tmax_f       DECIMAL(5,1),
    tmin_f       DECIMAL(5,1),
    prcp_in      DECIMAL(5,2),
    snow_in      DECIMAL(5,2),
    avg_wind_mph DECIMAL(5,1)
);

CREATE TABLE IF NOT EXISTS hourly_performance (
    service_date            DATE NOT NULL,
    hour_of_day             TINYINT NOT NULL,   -- 0-23 (service-day hours may go past 24)
    line_id                 VARCHAR(20) NOT NULL,
    trips_observed          INT,
    avg_travel_time_sec     DECIMAL(10,2),
    avg_dwell_time_sec      DECIMAL(10,2),
    avg_headway_sec         DECIMAL(10,2),
    PRIMARY KEY (service_date, hour_of_day, line_id),
    FOREIGN KEY (line_id) REFERENCES line(line_id),
    FOREIGN KEY (service_date) REFERENCES weather_daily(service_date)
);

CREATE TABLE IF NOT EXISTS scheduled_service_hourly (
    service_date               DATE NOT NULL,
    hour_of_day                TINYINT NOT NULL,
    line_id                    VARCHAR(20) NOT NULL,
    scheduled_trips            INT,
    scheduled_travel_time_sec  DECIMAL(10,2),
    scheduled_headway_sec      DECIMAL(10,2),
    PRIMARY KEY (service_date, hour_of_day, line_id),
    FOREIGN KEY (line_id) REFERENCES line(line_id)
);

CREATE TABLE IF NOT EXISTS alert (
    alert_id     VARCHAR(40) PRIMARY KEY,
    service_date DATE NOT NULL,
    line_id      VARCHAR(20),
    effect       VARCHAR(50),                   -- e.g. DELAY, SHUTTLE
    cause        VARCHAR(50),                   -- e.g. WEATHER, MAINTENANCE
    severity     TINYINT,
    start_time   DATETIME,
    end_time     DATETIME,
    FOREIGN KEY (line_id) REFERENCES line(line_id)
);

CREATE TABLE IF NOT EXISTS ridership_hourly (
    service_date DATE NOT NULL,
    hour_of_day  TINYINT NOT NULL,
    line_id      VARCHAR(20) NOT NULL,
    stop_id      VARCHAR(30) NOT NULL,
    gated_entries INT,
    PRIMARY KEY (service_date, hour_of_day, line_id, stop_id),
    FOREIGN KEY (line_id) REFERENCES line(line_id),
    FOREIGN KEY (stop_id) REFERENCES station(stop_id)
);

CREATE TABLE IF NOT EXISTS slow_zone (
    slow_zone_id   INT AUTO_INCREMENT PRIMARY KEY,
    service_date   DATE NOT NULL,
    line_id        VARCHAR(20) NOT NULL,
    direction      TINYINT,
    from_stop_id   VARCHAR(30),
    to_stop_id     VARCHAR(30),
    delay_sec      DECIMAL(10,2),
    FOREIGN KEY (line_id) REFERENCES line(line_id),
    FOREIGN KEY (from_stop_id) REFERENCES station(stop_id),
    FOREIGN KEY (to_stop_id) REFERENCES station(stop_id)
);

CREATE INDEX idx_perf_line_date ON hourly_performance(line_id, service_date);
CREATE INDEX idx_alert_date ON alert(service_date);
CREATE INDEX idx_slow_line_date ON slow_zone(line_id, service_date);

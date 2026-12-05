-- Stored programs for the weather data (owner: Finch)
-- Run after mbta_schema.sql. Safe to re-run: each object is dropped first.
USE mbta_delays;

DROP PROCEDURE IF EXISTS weather_impact;
DROP PROCEDURE IF EXISTS check_weather_row;
DROP TRIGGER IF EXISTS weather_daily_before_insert;
DROP TRIGGER IF EXISTS weather_daily_before_update;

DELIMITER //

-- weather_impact: for one line (or every line, if NULL is passed), compare the share of
-- long gaps and the headway ratio on heavy-snow days (at least p_min_snow_in inches),
-- lighter-snow days, rain days and dry days.
-- Example: CALL weather_impact('Green-B', 1.0);   CALL weather_impact(NULL, 2.0);
CREATE PROCEDURE weather_impact(
    IN p_line_id     VARCHAR(20),
    IN p_min_snow_in DECIMAL(5,2)
)
BEGIN
    IF p_min_snow_in IS NULL OR p_min_snow_in <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'p_min_snow_in must be greater than 0';
    END IF;
    IF p_line_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM line WHERE line_id = p_line_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Unknown line_id: see the line table';
    END IF;

    SELECT COALESCE(p_line_id, 'All lines') AS line_id,
           CASE WHEN w.snowfall_in >= p_min_snow_in
                    THEN CONCAT('1 snow ', p_min_snow_in, ' in+')
                WHEN w.snowfall_in > 0 THEN '2 lighter snow'
                WHEN w.precip_in > 0  THEN '3 rain'
                ELSE '4 dry' END AS weather_type,
           COUNT(DISTINCT p.service_date) AS days,
           SUM(p.headway_rows) AS arrivals_with_headway,
           ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps,
           ROUND(SUM(p.avg_headway_sec * p.headway_rows)
                 / SUM(p.scheduled_headway_sec * p.headway_rows), 3) AS headway_ratio
    FROM performance_hourly p
    JOIN weather_daily w ON w.service_date = p.service_date
    WHERE p_line_id IS NULL OR p.line_id = p_line_id
    GROUP BY weather_type
    HAVING SUM(p.headway_rows) > 0
    ORDER BY weather_type;
END //

-- check_weather_row: shared validation for the two triggers below. Rejects a weather
-- row whose low is above its high, whose amounts are negative, or whose temperatures
-- are outside what Boston has ever recorded (with a margin).
CREATE PROCEDURE check_weather_row(
    IN p_temp_max  DECIMAL(5,1),
    IN p_temp_min  DECIMAL(5,1),
    IN p_precip    DECIMAL(5,2),
    IN p_snowfall  DECIMAL(5,2),
    IN p_snow_depth DECIMAL(5,2)
)
BEGIN
    IF p_temp_max IS NOT NULL AND p_temp_min IS NOT NULL AND p_temp_min > p_temp_max THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'weather_daily: temp_min_f is higher than temp_max_f';
    END IF;
    IF p_temp_max > 115 OR p_temp_min < -40 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'weather_daily: temperature outside the plausible range';
    END IF;
    IF p_precip < 0 OR p_snowfall < 0 OR p_snow_depth < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'weather_daily: precipitation, snowfall and snow depth cannot be negative';
    END IF;
END //

-- Validate every new or changed weather row before it is saved.
CREATE TRIGGER weather_daily_before_insert
BEFORE INSERT ON weather_daily
FOR EACH ROW
BEGIN
    CALL check_weather_row(NEW.temp_max_f, NEW.temp_min_f, NEW.precip_in,
                           NEW.snowfall_in, NEW.snow_depth_in);
END //

CREATE TRIGGER weather_daily_before_update
BEFORE UPDATE ON weather_daily
FOR EACH ROW
BEGIN
    CALL check_weather_row(NEW.temp_max_f, NEW.temp_min_f, NEW.precip_in,
                           NEW.snowfall_in, NEW.snow_depth_in);
END //

DELIMITER ;

-- Examples
CALL weather_impact(NULL, 1.0);
CALL weather_impact('Green-B', 1.0);

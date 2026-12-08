-- ============================================================
-- Stored procedure: sp_line_performance
-- Group 1 - The T Is Late (Again) - CS3200 Final Project
--
--   For one MBTA subway line (route_id, e.g. 'Red', 'Green-B') and a
--   date range, how often did trains arrive with a gap longer than
--   1.5x the scheduled gap, and how does the actual gap compare to the
--   scheduled gap overall?
--
-- Returns one row:
--   headway_rows     - number of measured gaps in the range
--   long_gap_trips   - how many of those gaps were > 1.5x scheduled
--   long_gap_rate    - long_gap_trips / headway_rows (percent)
--   headway_ratio    - actual avg gap / scheduled avg gap (1.00 = on schedule)
--   late_5min_rate   - share of measurable trips more than 5 min late (percent)
--
-- Usage:   CALL sp_line_performance('Red', '2025-01-01', '2025-03-31');
-- ============================================================

USE mbta_delays;

DROP PROCEDURE IF EXISTS sp_line_performance;

DELIMITER $$

CREATE PROCEDURE sp_line_performance(
    IN p_line_id    VARCHAR(20),
    IN p_start_date DATE,
    IN p_end_date   DATE
)
BEGIN
    -- Input checks
    IF p_start_date > p_end_date THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Start date must be on or before end date.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM line WHERE line_id = p_line_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Unknown line_id. Use a route_id such as Red, Orange, Blue, Mattapan, Green-B.';
    END IF;

    SELECT
        p_line_id                                   AS line_id,
        p_start_date                                AS start_date,
        p_end_date                                  AS end_date,
        IFNULL(SUM(ph.headway_rows), 0)             AS headway_rows,
        IFNULL(SUM(ph.trips_long_gap), 0)           AS long_gap_trips,
        ROUND(100 * SUM(ph.trips_long_gap)
                  / NULLIF(SUM(ph.headway_rows), 0), 2)
                                                    AS long_gap_rate,
        ROUND(SUM(ph.avg_headway_sec * ph.headway_rows)
            / NULLIF(SUM(ph.scheduled_headway_sec * ph.headway_rows), 0), 3)
                                                    AS headway_ratio,
        ROUND(100 * SUM(ph.trips_late_5min)
                  / NULLIF(SUM(ph.trips_measurable), 0), 2)
                                                    AS late_5min_rate
    FROM performance_hourly ph
    WHERE ph.line_id = p_line_id
      AND ph.service_date BETWEEN p_start_date AND p_end_date
      AND ph.avg_headway_sec IS NOT NULL
      AND ph.scheduled_headway_sec IS NOT NULL;
END$$

DELIMITER ;

-- Test calls 
CALL sp_line_performance('Red',    '2025-01-01', '2025-03-31');
CALL sp_line_performance('Orange', '2025-01-01', '2025-03-31');
CALL sp_line_performance('Red',    '2024-01-01', '2025-12-31');

-- Should raise the error message:
-- CALL sp_line_performance('Purple', '2025-01-01', '2025-03-31');
-- CALL sp_line_performance('Red', '2025-03-31', '2025-01-01');
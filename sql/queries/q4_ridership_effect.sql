-- Q4: Does ridership affect performance?
-- Needs ridership_hourly to be loaded. Ridership exists only for gated stations, and
-- performance rows are first combined per station and hour so entries are not counted twice.
-- Analysis window: Jan 1, 2024 through Dec 31, 2025.
USE mbta_delays;

-- Q4a: Split every station-hour into four equal
-- groups by number of gated entries (quartile 1 = quietest, 4 = busiest). For each group,
-- what share of arrivals came after a long gap?
SELECT q.quartile,
       MIN(q.gated_entries) AS min_entries,
       MAX(q.gated_entries) AS max_entries,
       COUNT(*) AS station_hours,
       ROUND(100.0 * SUM(q.long_gaps) / SUM(q.hw_rows), 2) AS pct_long_gaps
FROM (
    SELECT a.*,
           NTILE(4) OVER (
               ORDER BY a.gated_entries, a.service_date, a.hour_of_day, a.station_id
           ) AS quartile
    FROM (
        SELECT r.service_date, r.hour_of_day, r.station_id, r.gated_entries,
               p.long_gaps, p.hw_rows
        FROM ridership_hourly r
        JOIN (
            SELECT service_date, hour_of_day, station_id,
                   SUM(trips_long_gap) AS long_gaps,
                   SUM(headway_rows) AS hw_rows
            FROM performance_hourly
            WHERE service_date >= '2024-01-01'
              AND service_date < '2026-01-01'
            GROUP BY service_date, hour_of_day, station_id
        ) p
          ON p.service_date = r.service_date
         AND p.hour_of_day = r.hour_of_day
         AND p.station_id = r.station_id
        WHERE r.service_date >= '2024-01-01'
          AND r.service_date < '2026-01-01'
          AND p.hw_rows > 0
    ) a
) q
GROUP BY q.quartile
ORDER BY q.quartile;

-- Q4 results verified with the equivalent quartile query in a local SQLite database,
-- using cleaned project data from Jan 1, 2024 through Dec 31, 2025.
-- The MySQL stored procedure still needs to be run against the configured project database.
-- quartile | min_entries | max_entries | station_hours | pct_long_gaps
--         1 |           0 |          40 |        217290 |         17.06
--         2 |          40 |         114 |        217290 |         15.32
--         3 |         114 |         238 |        217290 |         16.67
--         4 |         238 |        4082 |        217289 |         18.60
-- The rate was highest in the busiest quartile, but did not increase steadily.
-- Results: docs/q4_ridership_effect.csv
-- Chart: figures/q4_ridership_effect.svg

-- Q4 stored program: compare long-gap rates across ridership quartiles.
DROP PROCEDURE IF EXISTS sp_ridership_effect;
DELIMITER $$
CREATE PROCEDURE sp_ridership_effect(
    IN p_start_date DATE,
    IN p_end_date DATE
)
BEGIN
    IF p_start_date IS NULL OR p_end_date IS NULL OR p_end_date < p_start_date THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Provide a valid inclusive start and end date';
    END IF;

    WITH performance_by_station_hour AS (
        SELECT service_date,
               hour_of_day,
               station_id,
               SUM(trips_long_gap) AS long_gaps,
               SUM(headway_rows) AS hw_rows
        FROM performance_hourly
        WHERE service_date BETWEEN p_start_date AND p_end_date
        GROUP BY service_date, hour_of_day, station_id
    ),
    matched_station_hours AS (
        SELECT r.service_date,
               r.hour_of_day,
               r.station_id,
               r.gated_entries,
               p.long_gaps,
               p.hw_rows
        FROM ridership_hourly r
        JOIN performance_by_station_hour p
          ON p.service_date = r.service_date
         AND p.hour_of_day = r.hour_of_day
         AND p.station_id = r.station_id
        WHERE r.service_date BETWEEN p_start_date AND p_end_date
          AND p.hw_rows > 0
    ),
    ranked_station_hours AS (
        SELECT service_date,
               hour_of_day,
               station_id,
               gated_entries,
               long_gaps,
               hw_rows,
               NTILE(4) OVER (
                   ORDER BY gated_entries, service_date, hour_of_day, station_id
               ) AS quartile
        FROM matched_station_hours
    )
    SELECT quartile,
           MIN(gated_entries) AS min_entries,
           MAX(gated_entries) AS max_entries,
           COUNT(*) AS station_hours,
           ROUND(100.0 * SUM(long_gaps) / SUM(hw_rows), 2) AS pct_long_gaps
    FROM ranked_station_hours
    GROUP BY quartile
    ORDER BY quartile;
END$$
DELIMITER ;

-- Example call for the project window:
-- CALL sp_ridership_effect('2024-01-01', '2025-12-31');
-- Q4: Does ridership affect performance?
-- Needs ridership_hourly to be loaded. Ridership exists only for gated stations, and
-- performance rows are first combined per station and hour so entries are not counted twice.
USE mbta_delays;

-- Q4a: Split every station-hour into four equal
-- groups by number of gated entries (quartile 1 = quietest, 4 = busiest). For each group,
-- what share of arrivals came after a long gap?
SELECT q.quartile,
       MIN(q.gated_entries) AS min_entries,
       MAX(q.gated_entries) AS max_entries,
       COUNT(*) AS station_hours,
       ROUND(100 * SUM(q.long_gaps) / SUM(q.hw_rows), 2) AS pct_long_gaps
FROM (
    SELECT a.service_date, a.hour_of_day, a.station_id, a.gated_entries,
           a.long_gaps, a.hw_rows,
           NTILE(4) OVER (ORDER BY a.gated_entries) AS quartile
    FROM (
        SELECT r.service_date, r.hour_of_day, r.station_id, r.gated_entries,
               SUM(p.trips_long_gap) AS long_gaps,
               SUM(p.headway_rows) AS hw_rows
        FROM ridership_hourly r
        JOIN performance_hourly p
          ON p.service_date = r.service_date
         AND p.hour_of_day = r.hour_of_day
         AND p.station_id = r.station_id
        GROUP BY r.service_date, r.hour_of_day, r.station_id, r.gated_entries
    ) a
    WHERE a.hw_rows > 0
) q
GROUP BY q.quartile
ORDER BY q.quartile;
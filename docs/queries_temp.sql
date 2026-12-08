DESCRIBE mbta_delays.performance_hourly;
USE mbta_delays;

SELECT 'line' AS tbl, COUNT(*) AS n FROM line
UNION ALL SELECT 'station', COUNT(*) FROM station
UNION ALL SELECT 'line_station', COUNT(*) FROM line_station
UNION ALL SELECT 'direction', COUNT(*) FROM direction
UNION ALL SELECT 'service_date', COUNT(*) FROM service_date
UNION ALL SELECT 'time_period', COUNT(*) FROM time_period
UNION ALL SELECT 'performance_hourly', COUNT(*) FROM performance_hourly;

SELECT * FROM mbta_delays.station LIMIT 20;

SELECT COUNT(*) AS hourly_rows, SUM(trips_observed) AS arrivals FROM performance_hourly;

-- Q1a: For each line (Green is split into its four branches), what share of
-- arrivals came after a gap longer than 1.5 times the scheduled gap (a "long gap")?
SELECT l.line_name,
       SUM(p.trips_long_gap) AS long_gaps,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN line l ON l.line_id = p.line_id
GROUP BY l.line_id, l.line_name
HAVING SUM(p.headway_rows) > 0
ORDER BY pct_long_gaps DESC;

-- Q1b: How late are trains against the schedule, by line? Shown with how many
-- arrivals the number rests on, because schedule delay is only measured for planned trips.
SELECT l.line_name,
       SUM(p.trips_measurable) AS arrivals_measured,
       ROUND(100 * SUM(p.trips_measurable) / SUM(p.trips_observed), 1) AS pct_arrivals_measured,
       ROUND(SUM(p.avg_delay_sec * p.trips_measurable) / SUM(p.trips_measurable), 0) AS avg_delay_sec,
       ROUND(100 * SUM(p.trips_late_5min) / SUM(p.trips_measurable), 1) AS pct_over_5_min_late
FROM performance_hourly p
JOIN line l ON l.line_id = p.line_id
GROUP BY l.line_id, l.line_name
HAVING SUM(p.trips_measurable) > 0
ORDER BY pct_over_5_min_late DESC;

-- Q1c: Which 10 stations have the highest share of long gaps?
-- (Stations with very few arrivals are left out.)
SELECT st.station_name,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN station st ON st.station_id = p.station_id
GROUP BY st.station_id, st.station_name
HAVING SUM(p.headway_rows) >= 5000
ORDER BY pct_long_gaps DESC
LIMIT 10;

-- Q2a: For each hour of the day, what share of
-- arrivals came after a long gap?
SELECT p.hour_of_day,
       t.period_name,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN time_period t ON t.hour_of_day = p.hour_of_day
GROUP BY p.hour_of_day, t.period_name
HAVING SUM(p.headway_rows) >= 1000
ORDER BY p.hour_of_day;

-- Q2b: Do long gaps differ between weekdays and weekends within each
-- time-of-day period?
SELECT t.period_name,
       CASE WHEN s.is_weekend = 1 THEN 'Weekend' ELSE 'Weekday' END AS day_type,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN time_period t ON t.hour_of_day = p.hour_of_day
JOIN service_date s ON s.service_date = p.service_date
GROUP BY t.period_name, s.is_weekend
HAVING SUM(p.headway_rows) > 0
ORDER BY MIN(t.hour_of_day), s.is_weekend;

-- Q3a: On snow, rain and dry days, what share of
-- arrivals came after a long gap, and how do actual headways compare with the schedule?
-- (A day counts as snow if snowfall is above 0, otherwise rain if precipitation is above 0.)
SELECT CASE WHEN w.snowfall_in > 0 THEN 'snow'
            WHEN w.precip_in > 0 THEN 'rain'
            WHEN w.precip_in IS NULL THEN 'unknown'
            ELSE 'dry' END AS weather_type,
       COUNT(DISTINCT p.service_date) AS days,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps,
       ROUND(SUM(p.avg_headway_sec * p.headway_rows)
             / SUM(p.scheduled_headway_sec * p.headway_rows), 3) AS headway_ratio
FROM performance_hourly p
JOIN weather_daily w ON w.service_date = p.service_date
GROUP BY weather_type
HAVING SUM(p.headway_rows) > 0
ORDER BY pct_long_gaps DESC;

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

-- Q5a: For each line, how many slow zones were
-- recorded, how many distinct stretches of track they cover, and what is the average
-- posted speed limit?
SELECT l.line_name,
       COUNT(DISTINCT sz.slow_zone_id) AS slow_zones,
       COUNT(DISTINCT d.from_station_id, d.to_station_id) AS track_segments,
       ROUND(AVG(d.speed_limit_mph), 1) AS avg_speed_limit_mph
FROM slow_zone sz
JOIN line l ON l.line_id = sz.line_id
LEFT JOIN slow_zone_detail d ON d.slow_zone_id = sz.slow_zone_id
GROUP BY l.line_id, l.line_name
ORDER BY slow_zones DESC;

-- Q6a: For each line (Green branches combined),
-- how does the average time between trains compare with the scheduled time between trains?
-- (ratio above 1 = trains less frequent than scheduled)
SELECT CASE WHEN p.line_id LIKE 'Green%' THEN 'Green' ELSE p.line_id END AS line_group,
       ROUND(SUM(p.avg_headway_sec * p.headway_rows) / SUM(p.headway_rows) / 60, 2) AS actual_headway_min,
       ROUND(SUM(p.scheduled_headway_sec * p.headway_rows) / SUM(p.headway_rows) / 60, 2) AS scheduled_headway_min,
       ROUND(SUM(p.avg_headway_sec * p.headway_rows)
             / SUM(p.scheduled_headway_sec * p.headway_rows), 3) AS headway_ratio
FROM performance_hourly p
GROUP BY line_group
HAVING SUM(p.headway_rows) > 0
ORDER BY headway_ratio DESC;

-- Q6b: Data-quality check for schedule comparisons: for each month and line group,
-- what share of arrivals could be matched to the schedule well enough to measure delay?
SELECT s.year,
       s.month,
       CASE WHEN p.line_id LIKE 'Green%' THEN 'Green' ELSE p.line_id END AS line_group,
       SUM(p.trips_observed) AS arrivals,
       ROUND(100 * SUM(p.trips_measurable) / SUM(p.trips_observed), 1) AS pct_delay_measured
FROM performance_hourly p
JOIN service_date s ON s.service_date = p.service_date
GROUP BY s.year, s.month, line_group
ORDER BY line_group, s.year, s.month;

-- Q7a: Year over year (2024 vs 2025), how did each
-- line (Green branches combined) change? Schedule delay is shown with the number of
-- arrivals it rests on, because the share of arrivals matched to the schedule changes
-- over time.
SELECT s.year,
       CASE WHEN p.line_id LIKE 'Green%' THEN 'Green' ELSE p.line_id END AS line_group,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps,
       ROUND(SUM(p.avg_headway_sec * p.headway_rows)
             / SUM(p.scheduled_headway_sec * p.headway_rows), 3) AS headway_ratio,
       SUM(p.trips_measurable) AS arrivals_measured,
       ROUND(SUM(p.avg_delay_sec * p.trips_measurable) / SUM(p.trips_measurable), 0) AS avg_delay_sec
FROM performance_hourly p
JOIN service_date s ON s.service_date = p.service_date
GROUP BY s.year, line_group
HAVING SUM(p.headway_rows) > 0
ORDER BY line_group, s.year;

-- Q7b: Month by month, what share of arrivals came after a long gap, for each
-- line (Green branches combined)?
SELECT s.year,
       s.month,
       CASE WHEN p.line_id LIKE 'Green%' THEN 'Green' ELSE p.line_id END AS line_group,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN service_date s ON s.service_date = p.service_date
GROUP BY s.year, s.month, line_group
HAVING SUM(p.headway_rows) > 0
ORDER BY line_group, s.year, s.month;
-- Q2: What times of day do delays happen most?
-- Delays are measured as long gaps between trains (actual headway more than 1.5x scheduled).
USE mbta_delays;

-- Q2a: For each hour of the day, what share of
-- arrivals came after a long gap?
SELECT p.hour_of_day,
       t.period_name,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN time_period t ON t.hour_of_day = p.hour_of_day
GROUP BY p.hour_of_day, t.period_name
HAVING SUM(p.headway_rows) > 0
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
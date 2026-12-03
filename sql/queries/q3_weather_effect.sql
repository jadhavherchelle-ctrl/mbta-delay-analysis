-- Q3: How does weather affect delays?
-- Needs weather_daily to be loaded (one row per service date).
USE mbta_delays;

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
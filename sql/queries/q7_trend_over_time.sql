wha-- Q7: How has performance changed over the project window (2024-2025)?
USE mbta_delays;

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
-- Q6: How do actual subway operations compare to the schedule?
USE mbta_delays;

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
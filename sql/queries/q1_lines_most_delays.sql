-- Q1: Which subway lines experience the most delays?
-- Headway (the gap between consecutive trains) is the primary measure. Schedule delay is
-- secondary because many arrivals could not be matched to the schedule.
USE mbta_delays;

-- Q1a: For each line (Green is split into its
-- four branches), what share of arrivals came after a gap more than 1.5 times longer than
-- scheduled (a "long gap")?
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
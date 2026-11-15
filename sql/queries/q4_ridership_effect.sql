-- Q4: Does ridership affect performance?
USE mbta;
SELECT r.line_id, r.hour_of_day,
       SUM(r.gated_entries) AS entries,
       AVG(p.avg_dwell_time_sec) AS avg_dwell
FROM ridership_hourly r
JOIN hourly_performance p
  ON r.service_date = p.service_date AND r.hour_of_day = p.hour_of_day AND r.line_id = p.line_id
GROUP BY r.line_id, r.hour_of_day;

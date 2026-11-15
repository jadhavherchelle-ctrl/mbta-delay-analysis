-- Q2: What times of day do delays happen most?
USE mbta;
SELECT p.hour_of_day,
       AVG(p.avg_travel_time_sec - s.scheduled_travel_time_sec) AS avg_extra_sec
FROM hourly_performance p
JOIN scheduled_service_hourly s
  ON p.service_date = s.service_date AND p.hour_of_day = s.hour_of_day AND p.line_id = s.line_id
GROUP BY p.hour_of_day
ORDER BY p.hour_of_day;

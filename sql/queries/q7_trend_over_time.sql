-- Q7: How has performance changed over the past few years?
USE mbta;
SELECT YEAR(p.service_date) AS yr, p.line_id,
       AVG(p.avg_travel_time_sec - s.scheduled_travel_time_sec) AS avg_extra_sec
FROM hourly_performance p
JOIN scheduled_service_hourly s
  ON p.service_date = s.service_date AND p.hour_of_day = s.hour_of_day AND p.line_id = s.line_id
GROUP BY yr, p.line_id
ORDER BY p.line_id, yr;

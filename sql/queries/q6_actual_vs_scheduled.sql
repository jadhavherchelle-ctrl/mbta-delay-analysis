-- Q6: How do actual performances compare to the schedule? (headways)
USE mbta;
SELECT p.line_id,
       AVG(p.avg_headway_sec) AS actual_headway,
       AVG(s.scheduled_headway_sec) AS scheduled_headway
FROM hourly_performance p
JOIN scheduled_service_hourly s
  ON p.service_date = s.service_date AND p.hour_of_day = s.hour_of_day AND p.line_id = s.line_id
GROUP BY p.line_id;

-- Q3: How does weather affect delays?
USE mbta;
SELECT CASE WHEN w.snow_in > 0 THEN 'snow'
            WHEN w.prcp_in > 0 THEN 'rain'
            ELSE 'dry' END AS weather_type,
       AVG(p.avg_travel_time_sec - s.scheduled_travel_time_sec) AS avg_extra_sec,
       COUNT(*) AS n
FROM hourly_performance p
JOIN scheduled_service_hourly s
  ON p.service_date = s.service_date AND p.hour_of_day = s.hour_of_day AND p.line_id = s.line_id
JOIN weather_daily w ON p.service_date = w.service_date
GROUP BY weather_type;

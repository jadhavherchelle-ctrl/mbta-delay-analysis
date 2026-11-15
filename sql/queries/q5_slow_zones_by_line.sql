-- Q5: Which lines have the most slow zones?
USE mbta;
SELECT line_id, COUNT(DISTINCT from_stop_id, to_stop_id) AS slow_zone_segments,
       AVG(delay_sec) AS avg_delay_sec
FROM slow_zone
GROUP BY line_id
ORDER BY slow_zone_segments DESC;

-- Q5: Which lines have the most slow zones?
-- Needs slow_zone and slow_zone_detail to be loaded.
USE mbta_delays;

-- Q5a: For each line, how many slow zones were
-- recorded, how many distinct stretches of track they cover, and what is the average
-- posted speed limit?
SELECT l.line_name,
       COUNT(DISTINCT sz.slow_zone_id) AS slow_zones,
       COUNT(DISTINCT d.from_station_id, d.to_station_id) AS track_segments,
       ROUND(AVG(d.speed_limit_mph), 1) AS avg_speed_limit_mph
FROM slow_zone sz
JOIN line l ON l.line_id = sz.line_id
LEFT JOIN slow_zone_detail d ON d.slow_zone_id = sz.slow_zone_id
GROUP BY l.line_id, l.line_name
ORDER BY slow_zones DESC;
USE mbta_delays;

-- Query 1: Which subway lines had the most unique speed restrictions?

SELECT l.line_name,
       COUNT(sz.slow_zone_id) AS total_restrictions
FROM slow_zone sz
JOIN line l ON sz.line_id = l.line_id
GROUP BY l.line_id, l.line_name
ORDER BY total_restrictions DESC;


-- Query 2: Which stations were associated with the most slow zones?

SELECT s.station_name,
       COUNT(DISTINCT sd.slow_zone_id) AS total_restrictions
FROM station s
JOIN slow_zone_detail sd
    ON s.station_id = sd.from_station_id
    OR s.station_id = sd.to_station_id
GROUP BY s.station_id, s.station_name
ORDER BY total_restrictions DESC
LIMIT 10;


-- Query 3: Which cleared speed restrictions lasted the longest?

SELECT sz.slow_zone_id,
       l.line_name,
       sz.start_date,
       sz.end_date,
       DATEDIFF(sz.end_date, sz.start_date) AS duration_days
FROM slow_zone sz
JOIN line l ON sz.line_id = l.line_id
WHERE sz.end_date IS NOT NULL
ORDER BY duration_days DESC
LIMIT 10;


-- Query 4: Which subway lines had the lowest average recorded speed limits?

SELECT l.line_name,
       ROUND(AVG(sd.speed_limit_mph), 2) AS avg_speed_limit
FROM slow_zone_detail sd
JOIN slow_zone sz ON sd.slow_zone_id = sz.slow_zone_id
JOIN line l ON sz.line_id = l.line_id
GROUP BY l.line_id, l.line_name
ORDER BY avg_speed_limit;


-- Query 5: How did slow-zone activity change by month?

SELECT DATE_FORMAT(report_date, '%Y-%m') AS report_month,
       COUNT(DISTINCT slow_zone_id) AS total_restrictions
FROM slow_zone_detail
GROUP BY report_month
ORDER BY report_month;


-- Query 6: How did slow zones change between 2024 and 2025?

SELECT YEAR(report_date) AS report_year,
       COUNT(DISTINCT slow_zone_id) AS total_restrictions,
       COUNT(*) AS total_daily_records,
       ROUND(AVG(speed_limit_mph), 2) AS avg_speed_limit
FROM slow_zone_detail
GROUP BY report_year
ORDER BY report_year;

-- Q1: Which subway lines experience the most delays?
-- Headway (the gap between consecutive trains) is the primary measure. Schedule delay is
-- secondary because many arrivals could not be matched to the schedule.
USE mbta_delays;

-- Q1a: For each line (Green is split into its
-- four branches), what share of arrivals came after a gap more than 1.5 times the
-- scheduled gap (a "long gap")?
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
-- P.S. Schedule matching is unreliable for Red and Orange, so headway is the primary measure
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

-- Q2: What times of day do delays happen most?
-- Delays are measured as long gaps between trains (actual headway more than 1.5x scheduled).
USE mbta_delays;

-- Q2a: For each hour of the day, what share of
-- arrivals came after a long gap?
SELECT p.hour_of_day,
       t.period_name,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN time_period t ON t.hour_of_day = p.hour_of_day
GROUP BY p.hour_of_day, t.period_name
HAVING SUM(p.headway_rows) > 0
ORDER BY p.hour_of_day;

-- Q2b: Do long gaps differ between weekdays and weekends within each
-- time-of-day period?
SELECT t.period_name,
       CASE WHEN s.is_weekend = 1 THEN 'Weekend' ELSE 'Weekday' END AS day_type,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN time_period t ON t.hour_of_day = p.hour_of_day
JOIN service_date s ON s.service_date = p.service_date
GROUP BY t.period_name, s.is_weekend
HAVING SUM(p.headway_rows) > 0
ORDER BY MIN(t.hour_of_day), s.is_weekend;

-- Q3: How does weather affect delays?
-- Weather is daily (NOAA, Boston Logan Airport) and joins performance_hourly on service_date.
-- Headway is the main measure, as in Q1: a "long gap" is an arrival that came more than
-- 1.5 times the scheduled headway after the train before it.
-- Weather categories used throughout: a day is "snow" if any snow fell, otherwise "rain"
-- if any precipitation fell, otherwise "dry".
USE mbta_delays;

-- Q3a: On snow, rain and dry days, what share of arrivals came after a long gap,
-- and how do actual headways compare with the schedule (1.000 = exactly as scheduled)?
SELECT CASE WHEN w.snowfall_in > 0 THEN 'snow'
            WHEN w.precip_in > 0 THEN 'rain'
            WHEN w.precip_in IS NULL THEN 'unknown'
            ELSE 'dry' END AS weather_type,
       COUNT(DISTINCT p.service_date) AS days,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps,
       ROUND(SUM(p.avg_headway_sec * p.headway_rows)
             / SUM(p.scheduled_headway_sec * p.headway_rows), 3) AS headway_ratio
FROM performance_hourly p
JOIN weather_daily w ON w.service_date = p.service_date
GROUP BY weather_type
HAVING SUM(p.headway_rows) > 0
ORDER BY pct_long_gaps DESC;

-- Q3b: Does heavier rain or snow mean more long gaps? Days are grouped by how much
-- fell: light rain (under 0.5 in), heavy rain (0.5 in or more), light snow (under 1 in)
-- and heavy snow (1 in or more).
SELECT CASE WHEN w.snowfall_in >= 1   THEN '5 heavy snow (1 in+)'
            WHEN w.snowfall_in > 0    THEN '4 light snow (under 1 in)'
            WHEN w.precip_in >= 0.5   THEN '3 heavy rain (0.5 in+)'
            WHEN w.precip_in > 0      THEN '2 light rain (under 0.5 in)'
            ELSE '1 dry' END AS precipitation,
       COUNT(DISTINCT p.service_date) AS days,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN weather_daily w ON w.service_date = p.service_date
GROUP BY precipitation
HAVING SUM(p.headway_rows) > 0
ORDER BY precipitation;

-- Q3c: Which lines are hurt most by snow? For each line, the share of long gaps on
-- snow days and on dry days, and how many percentage points worse snow days are.
-- (The Green Line branches run partly on the street, so they may be more exposed.)
WITH day_type AS (
    SELECT service_date,
           CASE WHEN snowfall_in > 0 THEN 'snow'
                WHEN precip_in > 0 THEN 'rain'
                ELSE 'dry' END AS weather_type
    FROM weather_daily
)
SELECT l.line_name,
       ROUND(100 * SUM(CASE WHEN d.weather_type = 'dry'  THEN p.trips_long_gap END)
                 / SUM(CASE WHEN d.weather_type = 'dry'  THEN p.headway_rows END), 2) AS pct_long_gaps_dry,
       ROUND(100 * SUM(CASE WHEN d.weather_type = 'snow' THEN p.trips_long_gap END)
                 / SUM(CASE WHEN d.weather_type = 'snow' THEN p.headway_rows END), 2) AS pct_long_gaps_snow,
       ROUND(100 * SUM(CASE WHEN d.weather_type = 'snow' THEN p.trips_long_gap END)
                 / SUM(CASE WHEN d.weather_type = 'snow' THEN p.headway_rows END)
           - 100 * SUM(CASE WHEN d.weather_type = 'dry'  THEN p.trips_long_gap END)
                 / SUM(CASE WHEN d.weather_type = 'dry'  THEN p.headway_rows END), 2) AS points_worse_on_snow
FROM performance_hourly p
JOIN day_type d ON d.service_date = p.service_date
JOIN line l     ON l.line_id = p.line_id
GROUP BY l.line_id, l.line_name
HAVING SUM(CASE WHEN d.weather_type = 'snow' THEN p.headway_rows END) > 0
   AND SUM(CASE WHEN d.weather_type = 'dry'  THEN p.headway_rows END) > 0
ORDER BY points_worse_on_snow DESC;

-- Q3d: Do very hot or very cold days make trains late against the schedule?
-- Hot = high of 90F or more; very cold = low of 15F or less; everything else is mild.
-- Schedule delay is averaged over measurable (planned) arrivals only, as in Q1b.
SELECT CASE WHEN w.temp_max_f >= 90 THEN 'hot (high 90F+)'
            WHEN w.temp_min_f <= 15 THEN 'very cold (low 15F or below)'
            ELSE 'mild' END AS temperature,
       COUNT(DISTINCT p.service_date) AS days,
       SUM(p.trips_measurable) AS arrivals_measured,
       ROUND(SUM(p.avg_delay_sec * p.trips_measurable) / SUM(p.trips_measurable), 0) AS avg_delay_sec,
       ROUND(100 * SUM(p.trips_late_5min) / SUM(p.trips_measurable), 1) AS pct_over_5_min_late,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN weather_daily w ON w.service_date = p.service_date
GROUP BY temperature
HAVING SUM(p.trips_measurable) > 0
ORDER BY pct_over_5_min_late DESC;

-- Q3e: Is bad weather worse at rush hour? Share of long gaps in peak and off-peak
-- hours, on snow, rain and dry days.
SELECT CASE WHEN w.snowfall_in > 0 THEN 'snow'
            WHEN w.precip_in > 0 THEN 'rain'
            ELSE 'dry' END AS weather_type,
       CASE WHEN t.is_peak = 1 THEN 'peak' ELSE 'off-peak' END AS time_of_day,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN weather_daily w ON w.service_date = p.service_date
JOIN time_period t   ON t.hour_of_day = p.hour_of_day
GROUP BY weather_type, time_of_day
HAVING SUM(p.headway_rows) > 0
ORDER BY weather_type, time_of_day;

-- Q3f: Does a snowstorm keep hurting service the next day? Dry days right after a day
-- with 1 in or more of snow are compared with snow days and with other dry days.
-- LAG() looks up the previous calendar day's snowfall.
WITH weather_with_previous AS (
    SELECT service_date, snowfall_in, precip_in,
           LAG(snowfall_in) OVER (ORDER BY service_date) AS snowfall_day_before
    FROM weather_daily
)
SELECT CASE WHEN w.snowfall_in > 0 THEN '1 snow day'
            WHEN w.precip_in > 0 THEN '4 rain day (no snow)'
            WHEN w.snowfall_day_before >= 1 THEN '2 dry day after 1 in+ of snow'
            ELSE '3 other dry day' END AS day_type,
       COUNT(DISTINCT p.service_date) AS days,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps,
       ROUND(SUM(p.avg_headway_sec * p.headway_rows)
             / SUM(p.scheduled_headway_sec * p.headway_rows), 3) AS headway_ratio
FROM performance_hourly p
JOIN weather_with_previous w ON w.service_date = p.service_date
GROUP BY day_type
HAVING SUM(p.headway_rows) > 0
ORDER BY day_type;

-- Q4: Does ridership affect performance?
-- Needs ridership_hourly to be loaded. Ridership exists only for gated stations, and
-- performance rows are first combined per station and hour so entries are not counted twice.
-- Analysis window: Jan 1, 2024 through Dec 31, 2025.
USE mbta_delays;

-- Q4a: Split every station-hour into four equal
-- groups by number of gated entries (quartile 1 = quietest, 4 = busiest). For each group,
-- what share of arrivals came after a long gap?
SELECT q.quartile,
       MIN(q.gated_entries) AS min_entries,
       MAX(q.gated_entries) AS max_entries,
       COUNT(*) AS station_hours,
       ROUND(100.0 * SUM(q.long_gaps) / SUM(q.hw_rows), 2) AS pct_long_gaps
FROM (
    SELECT a.*,
           NTILE(4) OVER (
               ORDER BY a.gated_entries, a.service_date, a.hour_of_day, a.station_id
           ) AS quartile
    FROM (
        SELECT r.service_date, r.hour_of_day, r.station_id, r.gated_entries,
               p.long_gaps, p.hw_rows
        FROM ridership_hourly r
        JOIN (
            SELECT service_date, hour_of_day, station_id,
                   SUM(trips_long_gap) AS long_gaps,
                   SUM(headway_rows) AS hw_rows
            FROM performance_hourly
            WHERE service_date >= '2024-01-01'
              AND service_date < '2026-01-01'
            GROUP BY service_date, hour_of_day, station_id
        ) p
          ON p.service_date = r.service_date
         AND p.hour_of_day = r.hour_of_day
         AND p.station_id = r.station_id
        WHERE r.service_date >= '2024-01-01'
          AND r.service_date < '2026-01-01'
          AND p.hw_rows > 0
    ) a
) q
GROUP BY q.quartile
ORDER BY q.quartile;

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

-- Q5b: Which subway lines had the most unique speed restrictions?

SELECT l.line_name,
       COUNT(sz.slow_zone_id) AS total_restrictions
FROM slow_zone sz
JOIN line l ON sz.line_id = l.line_id
GROUP BY l.line_id, l.line_name
ORDER BY total_restrictions DESC;

-- Q5c: Which stations were associated with the most slow zones?

SELECT s.station_name,
       COUNT(DISTINCT sd.slow_zone_id) AS total_restrictions
FROM station s
JOIN slow_zone_detail sd
    ON s.station_id = sd.from_station_id
    OR s.station_id = sd.to_station_id
GROUP BY s.station_id, s.station_name
ORDER BY total_restrictions DESC
LIMIT 10;

-- Q5d: Which cleared speed restrictions lasted the longest?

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

-- Q5e: Which subway lines had the lowest average recorded speed limits?

SELECT l.line_name,
       ROUND(AVG(sd.speed_limit_mph), 2) AS avg_speed_limit
FROM slow_zone_detail sd
JOIN slow_zone sz ON sd.slow_zone_id = sz.slow_zone_id
JOIN line l ON sz.line_id = l.line_id
GROUP BY l.line_id, l.line_name
ORDER BY avg_speed_limit;

-- Q5f: How did slow-zone activity change by month?

SELECT DATE_FORMAT(report_date, '%Y-%m') AS report_month,
       COUNT(DISTINCT slow_zone_id) AS total_restrictions
FROM slow_zone_detail
GROUP BY report_month
ORDER BY report_month;

-- Q5g: How did slow zones change between 2024 and 2025?

SELECT YEAR(report_date) AS report_year,
       COUNT(DISTINCT slow_zone_id) AS total_restrictions,
       COUNT(*) AS total_daily_records,
       ROUND(AVG(speed_limit_mph), 2) AS avg_speed_limit
FROM slow_zone_detail
GROUP BY report_year
ORDER BY report_year;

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

-- Q7: How has performance changed over the project window (2024-2025)?
USE mbta_delays;

-- Q7a: Year over year (2024 vs 2025), how did each
-- line (Green branches combined) change? Schedule delay is shown with the number of
-- arrivals it rests on, because the share of arrivals matched to the schedule changes
-- over time.
SELECT s.year,
       CASE WHEN p.line_id LIKE 'Green%' THEN 'Green' ELSE p.line_id END AS line_group,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps,
       ROUND(SUM(p.avg_headway_sec * p.headway_rows)
             / SUM(p.scheduled_headway_sec * p.headway_rows), 3) AS headway_ratio,
       SUM(p.trips_measurable) AS arrivals_measured,
       ROUND(SUM(p.avg_delay_sec * p.trips_measurable) / SUM(p.trips_measurable), 0) AS avg_delay_sec
FROM performance_hourly p
JOIN service_date s ON s.service_date = p.service_date
GROUP BY s.year, line_group
HAVING SUM(p.headway_rows) > 0
ORDER BY line_group, s.year;

-- Q7b: Month by month, what share of arrivals came after a long gap, for each
-- line (Green branches combined)?
SELECT s.year,
       s.month,
       CASE WHEN p.line_id LIKE 'Green%' THEN 'Green' ELSE p.line_id END AS line_group,
       SUM(p.headway_rows) AS arrivals_with_headway,
       ROUND(100 * SUM(p.trips_long_gap) / SUM(p.headway_rows), 2) AS pct_long_gaps
FROM performance_hourly p
JOIN service_date s ON s.service_date = p.service_date
GROUP BY s.year, s.month, line_group
HAVING SUM(p.headway_rows) > 0
ORDER BY line_group, s.year, s.month;
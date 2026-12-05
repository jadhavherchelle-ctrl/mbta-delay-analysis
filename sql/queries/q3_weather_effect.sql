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

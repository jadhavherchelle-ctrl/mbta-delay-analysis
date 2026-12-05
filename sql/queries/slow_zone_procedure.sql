USE mbta_delays;

DROP PROCEDURE IF EXISTS slow_zone_summary;

DELIMITER //

CREATE PROCEDURE slow_zone_summary(
    IN selected_line VARCHAR(20)
)
BEGIN
    SELECT DATE_FORMAT(sd.report_date, '%Y-%m') AS report_month,
           COUNT(DISTINCT sz.slow_zone_id) AS total_restrictions,
           ROUND(AVG(sd.speed_limit_mph), 2) AS avg_speed_limit
    FROM slow_zone sz
    JOIN slow_zone_detail sd
        ON sz.slow_zone_id = sd.slow_zone_id
    WHERE sz.line_id = selected_line
    GROUP BY report_month
    ORDER BY report_month;
END //

DELIMITER ;

CALL slow_zone_summary('Red');
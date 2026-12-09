# Challenges log

Running record of problems we hit and how we solved them (needed for the final write-up).

| Date | Who | Problem | What we tried | Resolution |
|---|---|---|---|---|
| 2026-11-29 | Santiago | 31% of LAMP rows are ADDED (unplanned) trips with stand-in schedule matches | Compared delays with and without them | Kept and flagged them; excluded from schedule delay. Tested and ruled out as the cause of the line offsets. |
| 2026-11-29 | Santiago | Schedule delay has large line offsets (Orange about -350 s, Red about +435 s) | Excluded ADDED trips and first stops; checked time conversion | Offsets change from month to month, so lines are compared by headway, not schedule delay. |
| 2026-11-29 | Santiago | `trips_scheduled` cannot come from LAMP (it only lists trips that ran) | Looked for a scheduled-trip count in the LAMP columns | Removed the column from `performance_hourly`. |
| 2026-11-29 | Herchelle | Ridership gated entries come in 30-minute slots, but our tables are hourly | Aggregated the slots by hour | Aggregated to hourly. |
| 2026-11-29 | Herchelle | Ridership has Silver and Green rows (593,936) waiting on the line table decision | Held them out of the cleaned file | Dropped for now, pending the line table decision. |
| 2026-11-29 | Herchelle | Entries had decimal values | Rounded to whole numbers | Rounded to integers. |
| 2026-12-09 | Santiago | Share of arrivals matched to the schedule swings by month (Red 47.8% in Jul 2024, Mattapan 37.5% in Apr 2025) | Query Q6b by month and line | Schedule delay is always shown with its arrival count; Red's late rate is read with caution. |
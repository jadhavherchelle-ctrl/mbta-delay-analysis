# The T Is Late (Again): MBTA Subway Performance, Schedules, and Delays

**Team:** Santiago Cuervo, Arnav Deshpande, Alexander Finch, Herchelle Jadhav

## Research question
What actually drives subway delays on the MBTA?

## Approach
Research Analysis path: we design and populate an integrated MySQL database (`mbta_delays`) that
combines MBTA LAMP performance data, schedules, ridership, slow zones, and NOAA daily weather,
then use SQL to investigate delay drivers. Performance is summarized at an hourly level
(`performance_hourly`, about 4.27 million rows, Jan 2024 to Dec 2025) to keep the database manageable.

The main delay measure is **headway**: a "long gap" is a gap between trains more than 1.5 times the
scheduled gap. Schedule delay is secondary because only part of the arrivals can be matched to the
schedule. Definitions are in `docs/metric_definitions.md`.

## Research questions
1. Which subway lines experience the most delays?
2. What times of day do delays happen most?
3. How does weather affect delays?
4. Does ridership affect performance?
5. Which lines have the most slow zones?
6. How does actual performance compare to the schedule?
7. How has performance changed over the past few years?

## Setup
```bash
python -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env             # then fill in your own values (DB_NAME=mbta_delays)
```
Run every script from the repo root, as a module (for example `python -m src.clean.clean_lamp`).

## Pipeline (run in this order)
1. **Create the database and tables:** run `sql/mbta_schema.sql` in MySQL Workbench.
   Warning: it drops and recreates `mbta_delays`.
2. **Download data:** scripts in `src/download/` (LAMP, NOAA weather, MBTA open data).
3. **Clean LAMP performance data:** `python -m src.clean.clean_lamp`
4. **Load reference tables** (line, station, line_station, direction, service_date, time_period):
   `python -m src.load.load_reference`
5. **Load performance data:** `python -m src.load.load_performance`
6. **Weather:** `python -m src.clean.clean_weather`, then `python -m src.load.load_weather`
7. **Ridership:** `python -m src.clean.clean_ridership`, then `python -m src.load.load_ridership`
8. **Slow zones:** `src/clean_slow_zones.py`, `src/combine_slow_zones.py`, `src/prepare_slow_zones.py`,
   then `python -m src.load.load_slow_zones_mapped`
9. **Check the load:** run `sql/mbta_checks.sql` in Workbench (row counts per table).

## Queries and results
- `sql/queries/all_queries.sql`: all group queries for questions 1 to 7, each with its English question.
- `sql/stored_procedures/`: stored procedures (for example `sp_line_performance(line, start, end)`).
- `docs/results/`: saved output of each query (CSV).
- `figures/`: charts exported from the results.

## Data sources
- MBTA LAMP daily subway performance: https://performancedata.mbta.com/
- MBTA V3 API (routes and stops): https://api-v3.mbta.com/
- MBTA Open Data Portal (ridership, slow zones)
- NOAA daily Boston weather (station: Boston Logan, USW00014739)

## Repo structure
```
data/raw, data/processed   downloaded / cleaned data (not committed)
sql/mbta_schema.sql        database schema
sql/mbta_checks.sql        row-count checks after loading
sql/queries/               all_queries.sql plus one file per research question
sql/stored_procedures/     stored procedures
src/download, clean, load  pipeline scripts
notebooks/                 exploration
docs/                      ER diagram, metric definitions, challenges log, results, workflow
figures/                   exported charts
```

See `docs/WORKFLOW.md` for the Git workflow, `docs/metric_definitions.md` for how each measure is
computed, and `docs/challenges.md` for our problem log.
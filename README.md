# The T Is Late (Again): MBTA Subway Performance, Schedules, and Delays

**Team:** Santiago Cuervo, Arnav Deshpande, Alexander Finch, Herchelle Jadhav

## Research question
What actually drives subway delays on the MBTA?

## Approach
Research Analysis path: we design and populate an integrated MySQL database that
combines MBTA LAMP performance data, GTFS schedules, alerts, ridership, slow zones,
and NOAA daily weather, then use SQL to investigate delay drivers. Performance is
summarized at an hourly level to keep the database manageable.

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
cp .env.example .env             # then fill in your own values
```
1. Create the database and tables: run `sql/schema.sql` in MySQL Workbench.
2. Download data: scripts in `src/download/`
3. Clean and transform: scripts in `src/clean/`
4. Load into MySQL: scripts in `src/load/`
5. Run queries in `sql/queries/` and visualize in `notebooks/`

## Data sources
- MBTA LAMP: https://performancedata.mbta.com/
- MBTA GTFS schedule archive and alerts archive
- MBTA Open Data Portal (ridership, slow zones)
- NOAA daily Boston weather (station: Boston Logan, USW00014739)

## Repo structure
```
data/raw, data/processed   downloaded / cleaned data (not committed)
sql/schema.sql             database schema
sql/queries/               one query file per research question
src/download, clean, load  pipeline scripts
notebooks/                 exploration and visualization
docs/                      ER diagram, challenges log, team workflow
figures/                   exported charts
```

See `docs/WORKFLOW.md` for the Git workflow and `docs/challenges.md` for our problem log.

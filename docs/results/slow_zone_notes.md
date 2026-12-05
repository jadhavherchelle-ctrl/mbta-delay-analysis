# Slow Zone Analysis

## Data source

MBTA Open Data Portal: Rapid Transit Speed Restrictions by Day.

The analysis covers January 2024 through December 2025 using 24 monthly CSV files.

Place the original CSV files in `data/raw/Speed_Restrictions_by_Day/`.

## Running the scripts

After setting up the latest database schema and loading the reference tables, run the following commands from the project directory. The slow-zone tables should be empty for a fresh import.

- `python3 src/combine_slow_zones.py`
- `python3 src/clean_slow_zones.py`
- `python3 src/prepare_slow_zones.py`
- `python3 -m src.load.load_slow_zones_mapped`

## Data validation

- 358 unique speed restrictions
- 36,969 detail records
- 42 Green Line Trunk restrictions
- No missing or unexpected restriction IDs
- Normalization Check 3 completed

## Main findings

The Red Line had the most recorded restrictions at 160, followed by the Orange Line at 78. Recorded restrictions decreased from 265 in 2024 to 93 in 2025, a decrease of 64.9%. This does not directly measure changes in train delays.

## Results

Six SQL query results are saved in `docs/results/`, and three graphs are saved in `figures/`.

"""Raw NOAA daily rows -> data/processed/weather_daily.csv, with the column names in sql/mbta_schema.sql

Run from the repo root:  python -m src.clean.clean_weather
"""
import pandas as pd
from src.config import RAW_DIR, PROCESSED_DIR

START, END = "2024-01-01", "2025-12-31"
RENAME = {"DATE": "service_date", "TMAX": "temp_max_f", "TMIN": "temp_min_f",
          "PRCP": "precip_in", "SNOW": "snowfall_in", "SNWD": "snow_depth_in"}
COLS = list(RENAME.values())

if __name__ == "__main__":
    df = pd.read_csv(RAW_DIR / "noaa_boston_raw.csv").rename(columns=RENAME)
    for c in COLS:
        if c not in df:
            df[c] = None                      # a measurement NOAA did not return
    df["service_date"] = pd.to_datetime(df["service_date"]).dt.date
    df = df[(df["service_date"] >= pd.Timestamp(START).date()) &
            (df["service_date"] <= pd.Timestamp(END).date())]
    df = df[COLS].drop_duplicates("service_date").sort_values("service_date")
    expected = len(pd.date_range(START, END))
    if len(df) < expected:
        print(f"NOTE: NOAA returned {len(df)} of {expected} days; missing days get no weather row")
    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
    df.to_csv(PROCESSED_DIR / "weather_daily.csv", index=False)
    print("Wrote", len(df), "rows")

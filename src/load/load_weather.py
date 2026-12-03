"""Load data/processed/weather_daily.csv into MySQL weather_daily (columns per sql/mbta_schema.sql).

Run AFTER src.load.load_reference (weather_daily.service_date references service_date).
Run from the repo root:  python -m src.load.load_weather
"""
import pandas as pd
from src.config import PROCESSED_DIR
from src.load.db import get_connection

COLS = ["service_date", "temp_max_f", "temp_min_f", "precip_in", "snowfall_in", "snow_depth_in"]

if __name__ == "__main__":
    df = pd.read_csv(PROCESSED_DIR / "weather_daily.csv")
    df = df[COLS].astype(object).where(df[COLS].notna(), None)
    updates = ", ".join(f"{c}=VALUES({c})" for c in COLS[1:])
    conn = get_connection()
    cur = conn.cursor()
    cur.executemany(
        f"INSERT INTO weather_daily ({', '.join(COLS)}) VALUES ({', '.join(['%s'] * len(COLS))}) "
        f"ON DUPLICATE KEY UPDATE {updates}",
        [tuple(r) for r in df.itertuples(index=False)])
    conn.commit()
    print("Loaded", len(df), "weather rows")
    conn.close()

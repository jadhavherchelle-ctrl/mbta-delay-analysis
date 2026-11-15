"""Load data/processed/weather_daily.csv into MySQL weather_daily."""
import pandas as pd
from src.config import PROCESSED_DIR
from src.load.db import get_connection

if __name__ == "__main__":
    df = pd.read_csv(PROCESSED_DIR / "weather_daily.csv").where(lambda d: d.notna(), None)
    cols = ["service_date", "tmax_f", "tmin_f", "prcp_in", "snow_in", "avg_wind_mph"]
    for c in cols:
        if c not in df: df[c] = None
    conn = get_connection(); cur = conn.cursor()
    cur.executemany(
        "INSERT INTO weather_daily (service_date,tmax_f,tmin_f,prcp_in,snow_in,avg_wind_mph) "
        "VALUES (%s,%s,%s,%s,%s,%s) ON DUPLICATE KEY UPDATE tmax_f=VALUES(tmax_f)",
        [tuple(r) for r in df[cols].itertuples(index=False)])
    conn.commit(); print("Loaded", cur.rowcount); conn.close()

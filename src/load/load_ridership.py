"""Load data/processed/ridership_clean.csv into MySQL ridership_hourly."""
import pandas as pd
from src.config import PROCESSED_DIR
from src.load.db import get_connection

if __name__ == "__main__":
    df = pd.read_csv(PROCESSED_DIR / "ridership_clean.csv")
    cols = ["service_date", "hour_of_day", "station_id", "gated_entries"]
    conn = get_connection(); cur = conn.cursor()
    cur.execute("SELECT station_id FROM station"); stations = {r[0] for r in cur.fetchall()}
    ok = df["station_id"].isin(stations)
    print("Skipped (station not in DB):", int((~ok).sum()))
    rows = [tuple(r) for r in df[ok][cols].itertuples(index=False)]
    for i in range(0, len(rows), 10000):
        cur.executemany(
            "INSERT INTO ridership_hourly (service_date,hour_of_day,station_id,gated_entries) "
            "VALUES (%s,%s,%s,%s) ON DUPLICATE KEY UPDATE gated_entries=VALUES(gated_entries)",
            rows[i:i + 10000])
        conn.commit()
    print("Loaded", len(rows)); conn.close()

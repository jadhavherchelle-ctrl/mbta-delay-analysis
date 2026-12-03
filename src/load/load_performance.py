"""Load data/processed/performance_hourly_clean.csv into MySQL performance_hourly."""

import argparse

import pandas as pd

from src.config import PROCESSED_DIR
from src.load.db import get_connection

COLS = ["service_date", "hour_of_day", "line_id", "station_id", "direction_id",
        "trips_observed", "trips_added", "trips_measurable", "trips_late_5min",
        "trips_early_5min", "headway_rows", "trips_long_gap",
        "avg_headway_sec", "scheduled_headway_sec", "avg_delay_sec"]
INSERT = ("INSERT INTO performance_hourly (" + ",".join(COLS) + ") VALUES ("
          + ",".join(["%s"] * len(COLS)) + ")")
CHUNK = 50000   
BATCH = 10000   


def fetch(cur, query):
    cur.execute(query)
    return cur.fetchall()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--reload", action="store_true", help="empty performance_hourly first")
    parser.add_argument("--max-rows", type=int, default=None, help="only load this many CSV rows (test)")
    args = parser.parse_args()

    conn = get_connection()
    cur = conn.cursor()

    # What the foreign keys will accept
    valid_ls = {f"{a}|{b}" for a, b in fetch(cur, "SELECT line_id, station_id FROM line_station")}
    valid_ld = {f"{a}|{b}" for a, b in fetch(cur, "SELECT line_id, direction_id FROM direction")}
    valid_dates = {str(r[0]) for r in fetch(cur, "SELECT service_date FROM service_date")}
    valid_hours = {int(r[0]) for r in fetch(cur, "SELECT hour_of_day FROM time_period")}
    print("Reference rows:", len(valid_ls), "line/station,", len(valid_ld), "line/direction,",
          len(valid_dates), "dates,", len(valid_hours), "hours")
    if not (valid_ls and valid_ld and valid_dates and valid_hours):
        print("A reference table is empty. Load line, station, line_station, direction,")
        print("service_date and time_period first.")
        conn.close()
        return

    if args.reload:
        cur.execute("TRUNCATE TABLE performance_hourly")
        conn.commit()
        print("performance_hourly emptied")

    loaded = skipped = 0
    missing = set()
    reader = pd.read_csv(PROCESSED_DIR / "performance_hourly_clean.csv",
                         chunksize=CHUNK, nrows=args.max_rows)
    for chunk in reader:
        ls_key = chunk["line_id"] + "|" + chunk["station_id"]
        ld_key = chunk["line_id"] + "|" + chunk["direction_id"].astype(str)
        ls_ok = ls_key.isin(valid_ls)
        ld_ok = ld_key.isin(valid_ld)
        date_ok = chunk["service_date"].isin(valid_dates)
        hour_ok = chunk["hour_of_day"].isin(valid_hours)
        ok = ls_ok & ld_ok & date_ok & hour_ok

        # Remember which reference rows are missing
        missing |= set(("line_station " + ls_key[~ls_ok]).unique())
        missing |= set(("line_direction " + ld_key[~ld_ok]).unique())
        missing |= set(("service_date " + chunk.loc[~date_ok, "service_date"]).unique())
        missing |= set(("hour " + chunk.loc[~hour_ok, "hour_of_day"].astype(str)).unique())

        good = chunk.loc[ok, COLS]
        rows = good.astype(object).where(good.notna(), None).values.tolist()
        for i in range(0, len(rows), BATCH):
            cur.executemany(INSERT, rows[i:i + BATCH])
        conn.commit()
        loaded += len(rows)
        skipped += int((~ok).sum())
        print("Loaded", loaded, "| skipped", skipped)

    if missing:
        pd.Series(sorted(missing)).to_csv(PROCESSED_DIR / "performance_skipped.csv",
                                          index=False, header=["missing_reference"])
        print("Some rows were skipped. Missing reference rows are listed in "
              "data/processed/performance_skipped.csv")
    print("Done. Loaded", loaded, "rows, skipped", skipped)
    conn.close()

if __name__ == "__main__":
    main()
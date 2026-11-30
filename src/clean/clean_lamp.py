"""Clean MBTA LAMP subway performance files into hourly rows."""
import argparse
import time

import pandas as pd

from src.config import PROCESSED_DIR

URL = ("https://performancedata.mbta.com/lamp/subway-on-time-performance-v1/"
       "{d}-subway-on-time-performance-v1.parquet")
TZ = "America/New_York"
DELAY_LIMIT = 3600      # exclude delays beyond +/- 1 hour
LATE_EARLY = 300        # 5 minutes
HEADWAY_LIMIT = 3600    # exclude actual headways over 1 hour
LONG_GAP_RATIO = 1.5    # long gap = actual headway over 1.5x scheduled
DAYS_DIR = PROCESSED_DIR / "lamp_days"

NEEDED = ["service_date", "route_id", "parent_station", "direction_id", "trip_id",
          "stop_sequence", "stop_timestamp", "scheduled_arrival_time",
          "headway_trunk_seconds", "scheduled_headway_trunk"]


def clean_day(raw):
    """Turn one day of raw LAMP rows into hourly rows. Returns (hourly, drops)."""
    df = raw[NEEDED].copy()
    drops = {"rows_total": len(df)}

    # First stop of each trip and ADDED (unplanned) trips, found before any rows are dropped
    df["is_origin"] = df["stop_sequence"] == df.groupby("trip_id")["stop_sequence"].transform("min")
    df["added"] = df["trip_id"].str.startswith("ADDED-")

    # Rows we cannot place in a line, station, direction or hour
    keys_ok = df[["route_id", "parent_station", "direction_id"]].notna().all(axis=1)
    drops["dropped_missing_keys"] = int((~keys_ok).sum())
    df = df[keys_ok].copy()
    has_time = df["stop_timestamp"].notna()
    drops["dropped_no_arrival_time"] = int((~has_time).sum())
    df = df[has_time].copy()
    drops["rows_kept"] = len(df)

    # Clock hour of the arrival in Boston time, and delay against the schedule.
    # Scheduled times count seconds from the start of the service day (noon minus 12 hours).
    arrival = pd.to_datetime(df["stop_timestamp"], unit="s", utc=True).dt.tz_convert(TZ)
    df["hour_of_day"] = arrival.dt.hour
    noon = pd.to_datetime(df["service_date"].astype(str), format="%Y%m%d") + pd.Timedelta(hours=12)
    day_start = noon.dt.tz_localize(TZ) - pd.Timedelta(hours=12)
    df["delay_sec"] = (arrival - day_start).dt.total_seconds() - df["scheduled_arrival_time"]

    # Schedule delay only counts for planned trips, not at a trip's first stop,
    # and only if it is within +/- 1 hour
    eligible = ~df["added"] & ~df["is_origin"]
    drops["delay_no_schedule"] = int((eligible & df["delay_sec"].isna()).sum())
    in_range = df["delay_sec"].abs() <= DELAY_LIMIT
    drops["delay_out_of_range"] = int((eligible & df["delay_sec"].notna() & ~in_range).sum())
    df["delay_ok"] = eligible & df["delay_sec"].notna() & in_range
    df["late"] = df["delay_ok"] & (df["delay_sec"] > LATE_EARLY)
    df["early"] = df["delay_ok"] & (df["delay_sec"] < -LATE_EARLY)
    df["delay_used"] = df["delay_sec"].where(df["delay_ok"])

    # Headways: need both values; actual must be an hour or less
    both = df["headway_trunk_seconds"].notna() & (df["scheduled_headway_trunk"] > 0)
    drops["headway_over_limit"] = int((both & (df["headway_trunk_seconds"] > HEADWAY_LIMIT)).sum())
    df["headway_ok"] = both & (df["headway_trunk_seconds"] <= HEADWAY_LIMIT)
    df["long_gap"] = df["headway_ok"] & (
        df["headway_trunk_seconds"] > LONG_GAP_RATIO * df["scheduled_headway_trunk"])
    df["hw_used"] = df["headway_trunk_seconds"].where(df["headway_ok"])
    df["shw_used"] = df["scheduled_headway_trunk"].where(df["headway_ok"])

    # Aggregate to hourly
    df["service_date"] = pd.to_datetime(df["service_date"].astype(str), format="%Y%m%d").dt.date
    df["direction_id"] = df["direction_id"].astype(int)
    hourly = df.groupby(
        ["service_date", "hour_of_day", "route_id", "parent_station", "direction_id"],
        as_index=False,
    ).agg(
        trips_observed=("trip_id", "size"),
        trips_added=("added", "sum"),
        trips_measurable=("delay_ok", "sum"),
        trips_late_5min=("late", "sum"),
        trips_early_5min=("early", "sum"),
        headway_rows=("headway_ok", "sum"),
        trips_long_gap=("long_gap", "sum"),
        avg_headway_sec=("hw_used", "mean"),
        scheduled_headway_sec=("shw_used", "mean"),
        avg_delay_sec=("delay_used", "mean"),
    )
    hourly = hourly.rename(columns={"route_id": "line_id", "parent_station": "station_id"})
    for col in ["avg_headway_sec", "scheduled_headway_sec", "avg_delay_sec"]:
        hourly[col] = hourly[col].round(1)
    return hourly, drops


def read_day(day):
    """Read one day's Parquet file from LAMP, retrying a few times."""
    url = URL.format(d=day)
    for attempt in range(3):
        try:
            return pd.read_parquet(url)
        except Exception as err:
            print(f"  {day}: attempt {attempt + 1} failed ({err})")
            time.sleep(5)
    return None


def combine():
    """Stack all finished days into one CSV and list the line/station/direction combinations."""
    files = sorted(DAYS_DIR.glob("*.csv"))
    if not files:
        print("No daily files to combine")
        return
    allrows = pd.concat((pd.read_csv(f) for f in files), ignore_index=True)
    allrows.to_csv(PROCESSED_DIR / "performance_hourly_clean.csv", index=False)
    allrows[["line_id", "station_id"]].drop_duplicates().to_csv(
        PROCESSED_DIR / "lamp_line_station_pairs.csv", index=False)
    allrows[["line_id", "direction_id"]].drop_duplicates().to_csv(
        PROCESSED_DIR / "lamp_line_direction_pairs.csv", index=False)
    print("Combined", len(files), "days into", len(allrows), "rows")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--start", default="2024-01-01")
    parser.add_argument("--end", default="2025-12-31")
    parser.add_argument("--force", action="store_true", help="redo days that already have output")
    args = parser.parse_args()

    DAYS_DIR.mkdir(parents=True, exist_ok=True)
    drops_rows, failed = [], []
    for day in pd.date_range(args.start, args.end).strftime("%Y-%m-%d"):
        out = DAYS_DIR / f"{day}.csv"
        if out.exists() and not args.force:
            continue    # already done, so a crashed run can simply be restarted
        raw = read_day(day)
        if raw is None:
            failed.append(day)
            continue
        hourly, drops = clean_day(raw)
        hourly.to_csv(out, index=False)
        drops["service_date"] = day
        drops_rows.append(drops)
        print(day, len(raw), "rows ->", len(hourly), "hourly rows")

    if drops_rows:
        drops_path = PROCESSED_DIR / "lamp_drops.csv"
        pd.DataFrame(drops_rows).to_csv(
            drops_path, mode="a", header=not drops_path.exists(), index=False)
    if failed:
        print("FAILED days (rerun to retry):", failed)
    combine()


if __name__ == "__main__":
    main()
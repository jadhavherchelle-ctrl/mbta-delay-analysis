"""Aggregate raw gated entries (30-min slots) to hourly per station."""
import pandas as pd
from src.config import RAW_DIR, PROCESSED_DIR

LINES = {
    "Red Line": "Red",
    "Orange Line": "Orange",
    "Blue Line": "Blue",
    "Green Line": "Green",
    "Mattapan Line": "Mattapan",
}

if __name__ == "__main__":
    df = pd.concat([pd.read_csv(RAW_DIR / "gse_zip" / f"GSE_{y}.csv") for y in (2024, 2025)])
    df["service_date"] = pd.to_datetime(df["service_date"]).dt.date
    df["hour_of_day"] = df["time_period"].astype(str).str.extract(r"(\d{1,2}):\d{2}")[0].astype(int)
    df["station_id"] = df["stop_id"].astype("string").str.strip()
    df = df[df["service_date"].between(
        pd.Timestamp("2024-01-01").date(), pd.Timestamp("2025-12-31").date()
    )]
    df = df[df["route_or_line"].isin(LINES)]
    df = df.dropna(subset=["station_id", "gated_entries"])
    df = df[df["station_id"] != ""]
    hourly = df.groupby(
        ["service_date", "hour_of_day", "station_id"], as_index=False
    )["gated_entries"].sum()
    hourly["gated_entries"] = hourly["gated_entries"].round().astype(int)
    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
    hourly.to_csv(PROCESSED_DIR / "ridership_clean.csv", index=False)
    print("Wrote", len(hourly), "rows")

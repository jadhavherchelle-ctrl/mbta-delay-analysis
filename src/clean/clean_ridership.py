"""Clean MBTA gated station entries -> data/processed/ridership_clean.csv
Window: Jan 2024 - Dec 2025. One row per date, hour, line, stop."""
import pandas as pd
from src.config import RAW_DIR, PROCESSED_DIR

WINDOW_START = "2024-01-01"
WINDOW_END = "2025-12-31"

# Silver Line is bus, so it is dropped. Green is dropped until Finch says how his line table handles it.
LINE_MAP = {
    "Red Line": "Red",
    "Orange Line": "Orange",
    "Blue Line": "Blue",
    "Mattapan Line": "Mattapan",
}

if __name__ == "__main__":
    files = [RAW_DIR / "gse_zip" / "GSE_2024.csv",
             RAW_DIR / "gse_zip" / "GSE_2025.csv"]
    df = pd.concat([pd.read_csv(f) for f in files], ignore_index=True)
    print("Raw rows:", len(df))
    print("Raw lines:", df["route_or_line"].unique())

    df["service_date"] = pd.to_datetime(df["service_date"], errors="coerce").dt.normalize()
    df = df.dropna(subset=["service_date"])
    df = df[(df["service_date"] >= WINDOW_START) & (df["service_date"] <= WINDOW_END)]
    print("Rows in date window:", len(df))

    # time_period is a half-hour slot like 04:30:00; keep just the hour
    df["hour_of_day"] = df["time_period"].astype(str).str.extract(r"(\d{1,2}):\d{2}")[0].astype(int)

    df["gated_entries"] = pd.to_numeric(df["gated_entries"], errors="coerce")
    df = df.dropna(subset=["gated_entries"])
    df = df[df["gated_entries"] >= 0]

    df["stop_id"] = df["stop_id"].astype(str).str.strip()
    df["line_id"] = df["route_or_line"].astype(str).str.strip().map(LINE_MAP)
    print("Rows dropped (not in LINE_MAP):", df["line_id"].isna().sum())
    df = df.dropna(subset=["line_id"])

    keys = ["service_date", "hour_of_day", "line_id", "stop_id"]
    df = df.groupby(keys, as_index=False)["gated_entries"].sum()
    df["gated_entries"] = df["gated_entries"].round().astype(int)
    df["service_date"] = df["service_date"].dt.date

    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
    df.to_csv(PROCESSED_DIR / "ridership_clean.csv", index=False)
    print("Wrote", len(df), "rows")
    print(df.head())
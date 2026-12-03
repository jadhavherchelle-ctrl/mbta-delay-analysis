"""Download daily Boston weather (Logan Airport) from NOAA NCEI -> data/raw/noaa_boston_raw.csv

Uses the NCEI Access Data Service (daily-summaries / GHCN-Daily). No API token needed.
Window matches the project: 2024-01-01 to 2025-12-31.

Run from the repo root:  python -m src.download.download_noaa
"""
import requests
from src.config import RAW_DIR

URL = "https://www.ncei.noaa.gov/access/services/data/v1"
STATION = "USW00014739"            # Boston Logan International Airport
START, END = "2024-01-01", "2025-12-31"

if __name__ == "__main__":
    params = {
        "dataset": "daily-summaries",
        "stations": STATION,
        "startDate": START,
        "endDate": END,
        "dataTypes": "TMAX,TMIN,PRCP,SNOW,SNWD",
        "units": "standard",       # Fahrenheit and inches
        "format": "csv",
    }
    r = requests.get(URL, params=params, timeout=120)
    r.raise_for_status()
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    out = RAW_DIR / "noaa_boston_raw.csv"
    out.write_bytes(r.content)
    print("Saved", out, "-", len(r.text.splitlines()) - 1, "days")

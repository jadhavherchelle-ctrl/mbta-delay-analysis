"""Download daily Boston weather from NOAA CDO API (needs NOAA_TOKEN in .env).
Request a free token: https://www.ncdc.noaa.gov/cdo-web/token
"""
import os
import time
import requests
import pandas as pd
from dotenv import load_dotenv
from src.config import RAW_DIR, BOSTON_NOAA_STATION, START_YEAR, END_YEAR

load_dotenv()
URL = "https://www.ncdc.noaa.gov/cdo-web/api/v2/data"


def fetch_year(year: int) -> list[dict]:
    headers = {"token": os.environ["NOAA_TOKEN"]}
    rows, offset = [], 1
    while True:
        params = {
            "datasetid": "GHCND",
            "stationid": BOSTON_NOAA_STATION,
            "startdate": f"{year}-01-01",
            "enddate": f"{year}-12-31",
            "datatypeid": ["TMAX", "TMIN", "PRCP", "SNOW", "AWND"],
            "units": "standard",
            "limit": 1000,
            "offset": offset,
        }
        r = requests.get(URL, headers=headers, params=params, timeout=60)
        r.raise_for_status()
        data = r.json().get("results", [])
        if not data:
            break
        rows.extend(data)
        offset += 1000
        time.sleep(0.3)
    return rows


if __name__ == "__main__":
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    all_rows = []
    for y in range(START_YEAR, END_YEAR + 1):
        print("Fetching", y)
        all_rows.extend(fetch_year(y))
    df = pd.DataFrame(all_rows)
    df.to_csv(RAW_DIR / "noaa_boston_raw.csv", index=False)
    print("Saved", len(df), "rows")

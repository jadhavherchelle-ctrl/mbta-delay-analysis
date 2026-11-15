"""Pivot raw NOAA rows into one row per service_date -> data/processed/weather_daily.csv"""
import pandas as pd
from src.config import RAW_DIR, PROCESSED_DIR

if __name__ == "__main__":
    df = pd.read_csv(RAW_DIR / "noaa_boston_raw.csv")
    df["service_date"] = pd.to_datetime(df["date"]).dt.date
    wide = df.pivot_table(index="service_date", columns="datatype", values="value").reset_index()
    wide = wide.rename(columns={"TMAX": "tmax_f", "TMIN": "tmin_f", "PRCP": "prcp_in",
                                "SNOW": "snow_in", "AWND": "avg_wind_mph"})
    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
    wide.to_csv(PROCESSED_DIR / "weather_daily.csv", index=False)
    print("Wrote", len(wide), "rows")

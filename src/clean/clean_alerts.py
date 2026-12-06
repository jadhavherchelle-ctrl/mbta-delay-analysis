"""Clean MBTA subway alerts into alert and station-link rows."""
import json
import urllib.parse
import urllib.request
import zipfile
from datetime import date

import pandas as pd

from src.config import PROCESSED_DIR, RAW_DIR, SUBWAY_LINES

START, END = date(2024, 1, 1), date(2025, 12, 31)
API = "https://api-v3.mbta.com"
NEEDED = [
    "alert_id", "cause", "cause_detail", "effect", "severity", "active_period_start_date",
    "active_period_start_dt", "active_period_end_dt", "last_modified_dt",
    "header", "route_id", "route_type", "stop_id",
]
CAUSE_CATEGORIES = {
    "WEATHER": "Weather",
    "CONSTRUCTION": "Track",
    "MAINTENANCE": "Track",
    "TECHNICAL_PROBLEM": "Mechanical",
    "POLICE_ACTIVITY": "External",
    "ACCIDENT": "External",
    "MEDICAL_EMERGENCY": "External",
    "DEMONSTRATION": "External",
    "HOLIDAY": "External",
}


def read_alerts():
    """Read and filter the 2024-2025 annual archives."""
    frames = []
    for year in (2024, 2025):
        path = RAW_DIR / "alerts" / f"Alerts_{year}.zip"
        with zipfile.ZipFile(path) as archive:
            files = sorted(name for name in archive.namelist() if name.endswith(".csv"))
            if len(files) != 12:
                raise ValueError(f"Expected 12 monthly CSVs in {path.name}, found {len(files)}")
            for name in files:
                with archive.open(name) as stream:
                    df = pd.read_csv(
                        stream,
                        usecols=NEEDED,
                        dtype={"alert_id": "string", "route_id": "string", "stop_id": "string"},
                    )

                df["route_id"] = df["route_id"].str.strip()
                df["alert_id"] = df["alert_id"].str.strip()
                df["stop_id"] = df["stop_id"].str.strip()
                start = pd.to_datetime(df["active_period_start_dt"], utc=True, errors="coerce")
                active_date = pd.to_datetime(
                    df["active_period_start_date"], errors="coerce"
                ).dt.date
                active_date = active_date.where(active_date.notna(), start.dt.date)
                route_type = pd.to_numeric(df["route_type"], errors="coerce")
                keep = (
                    route_type.isin([0, 1])
                    & df["route_id"].isin(SUBWAY_LINES)
                    & df["alert_id"].notna()
                    & df["alert_id"].ne("")
                    & active_date.ge(START)
                    & active_date.le(END)
                )
                if not keep.any():
                    continue

                df = df.loc[keep].copy()
                df["active_start"] = start.loc[keep].fillna(
                    pd.to_datetime(df["active_period_start_date"], utc=True, errors="coerce")
                )
                df["active_end"] = pd.to_datetime(
                    df["active_period_end_dt"], utc=True, errors="coerce"
                )
                df["last_modified"] = pd.to_datetime(
                    df["last_modified_dt"], utc=True, errors="coerce"
                )
                df["cause_code"] = (
                    df["cause"].fillna("UNKNOWN_CAUSE").str.strip().str.upper()
                    .replace("", "UNKNOWN_CAUSE").str.slice(0, 50)
                )
                frames.append(df)

    if not frames:
        raise ValueError("No 2024-2025 subway alerts were found in the archives")
    return pd.concat(frames, ignore_index=True)


def parent_stations(stop_ids):
    """Map stop IDs to parent station IDs using the MBTA V3 API."""
    parents = {stop: stop for stop in stop_ids if stop.startswith("place-")}
    ids = sorted(set(stop_ids) - set(parents))
    for index in range(0, len(ids), 50):
        batch = ids[index:index + 50]
        query = urllib.parse.urlencode({
            "filter[id]": ",".join(batch),
            "include": "parent_station",
            "page[limit]": str(len(batch)),
        })
        request = urllib.request.Request(
            f"{API}/stops?{query}", headers={"User-Agent": "mbta-delay-analysis/1.0"}
        )
        with urllib.request.urlopen(request, timeout=30) as response:
            stops = json.load(response).get("data", [])
        for stop in stops:
            parent = stop.get("relationships", {}).get("parent_station", {}).get("data")
            if parent:
                parents[stop["id"]] = parent["id"]
            elif stop["attributes"].get("location_type") == 1:
                parents[stop["id"]] = stop["id"]
    return parents


def reference_pairs():
    """Read the same line/station keys used to load the reference table."""
    paths = [
        PROCESSED_DIR / "lamp_line_station_pairs.csv",
        PROCESSED_DIR.parent.parent / "docs" / "lamp_line_station_pairs.csv",
    ]
    for path in paths:
        if path.exists():
            pairs = pd.read_csv(path, dtype=str)
            return set(zip(pairs["line_id"], pairs["station_id"]))
    raise FileNotFoundError("lamp_line_station_pairs.csv not found")


def mysql_datetime(values):
    return values.dt.tz_convert(None).dt.strftime("%Y-%m-%d %H:%M:%S").fillna("")


def main():
    rows = read_alerts()
    rows["severity"] = pd.to_numeric(rows["severity"], errors="coerce").astype("Int64")
    stop_ids = {stop for stop in rows["stop_id"].dropna().astype(str) if stop}
    rows["station_id"] = rows["stop_id"].map(parent_stations(stop_ids))

    latest = rows.sort_values("last_modified", na_position="first").drop_duplicates(
        "alert_id", keep="last"
    )
    bounds = rows.groupby("alert_id", as_index=False).agg(
        start_time=("active_start", "min"), end_time=("active_end", "max")
    )
    alerts = latest[
        ["alert_id", "cause_code", "effect", "severity", "header"]
    ].rename(columns={"header": "header_text"}).merge(bounds, on="alert_id")
    alerts["start_time"] = mysql_datetime(alerts["start_time"])
    alerts["end_time"] = mysql_datetime(alerts["end_time"])
    alerts["header_text"] = alerts["header_text"].str.slice(0, 500)
    alerts["effect"] = alerts["effect"].str.slice(0, 50)
    alerts = alerts[
        ["alert_id", "cause_code", "effect", "severity", "start_time", "end_time", "header_text"]
    ]

    details = rows[["cause_code", "cause_detail"]].dropna().copy()
    details["cause_detail"] = details["cause_detail"].str.strip()
    details = details[
        details["cause_detail"].ne("")
        & details["cause_detail"].str.upper().ne(details["cause_code"])
    ].drop_duplicates("cause_code")
    causes = rows[["cause_code"]].drop_duplicates().merge(details, on="cause_code", how="left")
    causes["description"] = causes["cause_detail"].fillna(
        causes["cause_code"].str.replace("_", " ", regex=False).str.title()
    ).str.slice(0, 200)
    causes["cause_category"] = causes["cause_code"].map(CAUSE_CATEGORIES).fillna("Unknown")
    causes = causes[["cause_code", "description", "cause_category"]]

    candidates = rows.dropna(subset=["route_id", "stop_id"])[
        ["alert_id", "route_id", "station_id"]
    ].rename(columns={"route_id": "line_id"})
    unmapped = int(candidates["station_id"].isna().sum())
    links = candidates.dropna(subset=["station_id"]).drop_duplicates()
    valid_pairs = reference_pairs()
    valid = links.apply(lambda row: (row["line_id"], row["station_id"]) in valid_pairs, axis=1)
    skipped = int((~valid).sum())
    links = links.loc[valid].reset_index(drop=True)

    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
    causes.to_csv(PROCESSED_DIR / "alert_cause_clean.csv", index=False)
    alerts.to_csv(PROCESSED_DIR / "alert_clean.csv", index=False)
    links.to_csv(PROCESSED_DIR / "alert_line_station_clean.csv", index=False)
    print(
        "Wrote", len(alerts), "alerts,", len(causes), "causes,",
        len(links), "alert/line/station pairs;",
        skipped, "unsupported pairs and", unmapped, "unmapped stop rows.",
    )


if __name__ == "__main__":
    main()

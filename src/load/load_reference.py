"""Fill the reference tables: line, station, line_station, direction, service_date, time_period."""
import json
import urllib.parse
import urllib.request

import pandas as pd
from pandas.tseries.holiday import USFederalHolidayCalendar

from src.config import PROCESSED_DIR
from src.load.db import get_connection

API = "https://api-v3.mbta.com"
START, END = "2024-01-01", "2025-12-31"
# Stations in LAMP that the stops API no longer lists
KNOWN_NAMES = {"place-fbkst": "Fairbanks Street"}


def find_pairs(name):
    """Look for a pairs file in data/processed first, then in docs/."""
    for folder in (PROCESSED_DIR, PROCESSED_DIR.parent.parent / "docs"):
        path = folder / name
        if path.exists():
            return pd.read_csv(path)
    raise FileNotFoundError(f"{name} not found in data/processed or docs")


def api_get_full(path, params):
    """Return the whole JSON reply (data plus any included records)."""
    url = f"{API}{path}?" + urllib.parse.urlencode(params)
    with urllib.request.urlopen(url, timeout=30) as resp:
        return json.load(resp)


def api_get(path, params):
    return api_get_full(path, params)["data"]


def period(hour):
    """Time-of-day label. (is_peak is a generated column: MySQL derives it from the label.)"""
    if hour <= 4 or hour >= 23:
        return "Late Night"
    if hour == 5:
        return "Early"
    if hour <= 8:
        return "AM Peak"
    if hour <= 14:
        return "Midday"
    if hour <= 18:
        return "PM Peak"
    return "Evening"


def main():
    conn = get_connection()    
    cur = conn.cursor()

    ls_pairs = find_pairs("lamp_line_station_pairs.csv")
    ld_pairs = find_pairs("lamp_line_direction_pairs.csv")
    line_ids = sorted(set(ls_pairs["line_id"]) | set(ld_pairs["line_id"]))
    station_ids = sorted(set(ls_pairs["station_id"]))

    # Lines and direction labels from the routes API
    routes = {r["id"]: r["attributes"] for r in api_get("/routes", {"filter[type]": "0,1"})}
    lines = []
    by_id = {}
    for lid in line_ids:
        attrs = routes.get(lid)
        if attrs is None:
            print("WARNING: line not found in the API:", lid)
            lines.append((lid, lid, lid.split("-")[0]))
            continue
        color = lid.split("-")[0]
        if color == "Mattapan":
            color = "Red"      
        lines.append((lid, attrs["long_name"], color))

    directions = []
    for _, row in ld_pairs.iterrows():
        attrs = routes.get(row["line_id"])
        i = int(row["direction_id"])
        if attrs is None:
            directions.append((row["line_id"], i, f"Direction {i}", None))
        else:
            directions.append((row["line_id"], i, attrs["direction_names"][i],
                               attrs["direction_destinations"][i]))

    # Green Line trunk: the track shared by the B/C/D/E branches (Kenmore and east).
    # It is not a GTFS route, so it is added by hand. Slow zone records on the
    # shared track use it, so they are not copied onto every branch.
    lines.append(("Green-Trunk", "Green Line - Trunk (shared track)", "Green"))
    directions += [("Green-Trunk", 0, "West", None),
                   ("Green-Trunk", 1, "East", None)]

    # Stations from the stops API
    for lid in line_ids:
        reply = api_get_full("/stops", {"filter[route]": lid, "include": "parent_station",
                                        "page[limit]": "500"})
        for item in reply.get("included", []) + reply.get("data", []):
            if item["id"].startswith("place-"):
                by_id[item["id"]] = item["attributes"]
    print("Stations found in the API:", len(by_id), "| stations in our data:", len(station_ids))
    stations = []
    for sid in station_ids:
        attrs = by_id.get(sid)
        if attrs is None and sid in KNOWN_NAMES:
            stations.append((sid, KNOWN_NAMES[sid], None, None))
        elif attrs is None:
            print("WARNING: station not found in the API, using its ID as the name:", sid)
            stations.append((sid, sid, None, None))
        else:
            stations.append((sid, attrs["name"], attrs["latitude"], attrs["longitude"]))

    # Dates and hours
    holidays = set(USFederalHolidayCalendar().holidays(start=START, end=END))
    # is_weekend is a generated column, computed by MySQL from day_of_week
    dates = [(d.date(), d.year, d.month, d.day_of_week + 1, int(d in holidays))
             for d in pd.date_range(START, END)]
    hours = [(h, period(h)) for h in range(28)]
    line_station = [(a, b) for a, b in zip(ls_pairs["line_id"], ls_pairs["station_id"])]

    cur.executemany(
        "INSERT INTO line (line_id, line_name, line_color) VALUES (%s,%s,%s) "
        "ON DUPLICATE KEY UPDATE line_name=VALUES(line_name), line_color=VALUES(line_color)", lines)
    cur.executemany(
        "INSERT INTO station (station_id, station_name, latitude, longitude) VALUES (%s,%s,%s,%s) "
        "ON DUPLICATE KEY UPDATE station_name=VALUES(station_name), "
        "latitude=VALUES(latitude), longitude=VALUES(longitude)", stations)
    cur.executemany(
        "INSERT INTO direction (line_id, direction_id, direction_name, destination) "
        "VALUES (%s,%s,%s,%s) ON DUPLICATE KEY UPDATE direction_name=VALUES(direction_name), "
        "destination=VALUES(destination)", directions)
    cur.executemany(
        "INSERT INTO service_date (service_date, year, month, day_of_week, is_holiday) "
        "VALUES (%s,%s,%s,%s,%s) ON DUPLICATE KEY UPDATE year=VALUES(year), month=VALUES(month), "
        "day_of_week=VALUES(day_of_week), is_holiday=VALUES(is_holiday)",
        dates)
    cur.executemany(
        "INSERT INTO time_period (hour_of_day, period_name) VALUES (%s,%s) "
        "ON DUPLICATE KEY UPDATE period_name=VALUES(period_name)", hours)
    cur.executemany(
        "INSERT IGNORE INTO line_station (line_id, station_id) VALUES (%s,%s)", line_station)
    conn.commit()
    conn.close()
    print("Loaded:", len(lines), "lines,", len(stations), "stations,", len(directions),
          "directions,", len(dates), "dates,", len(hours), "hours,", len(line_station),
          "line/station pairs")


if __name__ == "__main__":
    main()
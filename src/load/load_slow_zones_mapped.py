import pandas as pd
from src.load.db import get_connection

df = pd.read_csv("data/processed/slow_zones_mapped.csv", dtype={"ID": str})

all_ids = pd.read_csv(
    "data/processed/slow_zones_2024_2025.csv",
    dtype={"ID": str}
)["ID"]

id_map = {
    original: i + 1
    for i, original in enumerate(sorted(all_ids.unique()))
}

pd.DataFrame(
    list(id_map.items()),
    columns=["original_mbta_id", "slow_zone_id"]
).to_csv("data/processed/slow_zone_id_mapping.csv", index=False)

zones = df.groupby("ID", as_index=False).agg({
    "line_id": "first",
    "direction_id": "first",
    "Date_Restriction_Reported": "first",
    "Date_Restriction_Cleared": "first"
})

zone_rows = [
    (id_map[r.ID], r.line_id, int(r.direction_id),
     r.Date_Restriction_Reported,
     None if pd.isna(r.Date_Restriction_Cleared)
     else r.Date_Restriction_Cleared)
    for r in zones.itertuples(index=False)
]

detail_rows = [
    (id_map[r.ID], r.Calendar_Date, r.from_station_id,
     r.to_station_id, int(r.speed_limit_mph),
     float(r.Restriction_Distance_Miles),
     r.Restriction_Status)
    for r in df.itertuples(index=False)
]

conn = get_connection()
conn.autocommit = False
cur = conn.cursor()

try:
    cur.execute("SELECT COUNT(*) FROM slow_zone")
    zone_count = cur.fetchone()[0]

    cur.execute("SELECT COUNT(*) FROM slow_zone_detail")
    detail_count = cur.fetchone()[0]

    if zone_count or detail_count:
        raise RuntimeError("Tables already contain data. Import stopped.")

    cur.executemany("""
        INSERT INTO slow_zone
        (slow_zone_id, line_id, direction_id, start_date, end_date)
        VALUES (%s, %s, %s, %s, %s)
    """, zone_rows)

    for i in range(0, len(detail_rows), 2000):
        cur.executemany("""
            INSERT INTO slow_zone_detail
            (slow_zone_id, report_date, from_station_id,
             to_station_id, speed_limit_mph,
             distance_mi, restriction_status)
            VALUES (%s, %s, %s, %s, %s, %s, %s)
        """, detail_rows[i:i + 2000])

    conn.commit()
    print("Slow zones loaded:", len(zone_rows))
    print("Slow zone details loaded:", len(detail_rows))
    print("Import successful")

except Exception:
    conn.rollback()
    raise

finally:
    conn.close()

"""Load cleaned MBTA alerts into alert_cause, alert, and alert_line_station."""
import pandas as pd

from src.config import PROCESSED_DIR
from src.load.db import get_connection

CHUNK_SIZE = 10_000


def records(frame, columns):
    """Yield DB-ready tuples, replacing pandas missing values with SQL NULL."""
    for row in frame[columns].itertuples(index=False, name=None):
        yield tuple(None if pd.isna(value) else value for value in row)


def load_in_batches(cursor, query, rows):
    loaded = 0
    batch = []
    for row in rows:
        batch.append(row)
        if len(batch) == CHUNK_SIZE:
            cursor.executemany(query, batch)
            loaded += len(batch)
            batch.clear()
    if batch:
        cursor.executemany(query, batch)
        loaded += len(batch)
    return loaded


def main():
    causes = pd.read_csv(PROCESSED_DIR / "alert_cause_clean.csv")
    alerts = pd.read_csv(PROCESSED_DIR / "alert_clean.csv")
    links = pd.read_csv(PROCESSED_DIR / "alert_line_station_clean.csv")
    if causes.empty or alerts.empty:
        raise ValueError("Cleaned alert causes and alerts must not be empty")
    alerts["alert_id"] = alerts["alert_id"].astype(str)
    links["alert_id"] = links["alert_id"].astype(str)
    links["line_id"] = links["line_id"].astype(str)
    links["station_id"] = links["station_id"].astype(str)

    cause_columns = ["cause_code", "description", "cause_category"]
    alert_columns = [
        "alert_id",
        "cause_code",
        "effect",
        "severity",
        "start_time",
        "end_time",
        "header_text",
    ]
    link_columns = ["alert_id", "line_id", "station_id"]

    connection = get_connection()
    cursor = connection.cursor()
    try:
        cursor.execute("SELECT line_id, station_id FROM line_station")
        valid_pairs = set(cursor.fetchall())
        valid_alert_ids = set(alerts["alert_id"])
        pair_mask = links.apply(
            lambda row: (row["line_id"], row["station_id"]) in valid_pairs, axis=1
        )
        alert_mask = links["alert_id"].isin(valid_alert_ids)
        valid_links = links.loc[pair_mask & alert_mask]
        skipped_links = len(links) - len(valid_links)

        causes_loaded = load_in_batches(
            cursor,
            "INSERT INTO alert_cause (cause_code,description,cause_category) "
            "VALUES (%s,%s,%s) ON DUPLICATE KEY UPDATE "
            "description=VALUES(description), cause_category=VALUES(cause_category)",
            records(causes, cause_columns),
        )
        alerts_loaded = load_in_batches(
            cursor,
            "INSERT INTO alert "
            "(alert_id,cause_code,effect,severity,start_time,end_time,header_text) "
            "VALUES (%s,%s,%s,%s,%s,%s,%s) ON DUPLICATE KEY UPDATE "
            "cause_code=VALUES(cause_code), effect=VALUES(effect), "
            "severity=VALUES(severity), start_time=VALUES(start_time), "
            "end_time=VALUES(end_time), header_text=VALUES(header_text)",
            records(alerts, alert_columns),
        )
        links_loaded = load_in_batches(
            cursor,
            "INSERT IGNORE INTO alert_line_station (alert_id,line_id,station_id) "
            "VALUES (%s,%s,%s)",
            records(valid_links, link_columns),
        )
        connection.commit()
    finally:
        cursor.close()
        connection.close()

    print(
        "Loaded",
        causes_loaded,
        "causes,",
        alerts_loaded,
        "alerts,",
        links_loaded,
        "alert/line/station pairs; skipped",
        skipped_links,
        "invalid links.",
    )


if __name__ == "__main__":
    main()

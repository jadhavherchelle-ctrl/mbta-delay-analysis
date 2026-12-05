import pandas as pd

df = pd.read_csv(
    "data/processed/slow_zones_cleaned.csv",
    dtype={"ID": str},
    low_memory=False
)

df["Calendar_Date"] = pd.to_datetime(df["Calendar_Date"])

df = df[
    (df["Calendar_Date"] >= "2024-01-01") &
    (df["Calendar_Date"] < "2026-01-01")
].copy()

branch_map = {
    "Green Line Trunk": "Green-Trunk",
    "Blue Line": "Blue",
    "Orange Line": "Orange",
    "Red Line - Braintree": "Red",
    "Red Line - Ashmont": "Red",
    "Red Line - Mattapan": "Mattapan",
    "Green Line - B": "Green-B",
    "Green Line - C": "Green-C",
    "Green Line - D": "Green-D",
    "Green Line - E": "Green-E"
}

direction_map = {
    "WB": 0, "EB": 1,
    "SB": 0, "NB": 1,
    "OB": 0, "IB": 1
}

branch = df["Branch"].str.replace(r"[–—]", "-", regex=True)

df["line_id"] = branch.map(branch_map)
df["direction_id"] = df["Track_Direction"].map(direction_map)

mask = (
    df["to_station_id"].isna() &
    df["Location_Type"].eq("Station")
)

df.loc[mask, "to_station_id"] = df.loc[mask, "from_station_id"]

ready = df[
    df["line_id"].notna() &
    df["direction_id"].notna()
]

pending = df.drop(ready.index)

print("Total records:", len(df))
print("Mapped records:", len(ready))
print("Pending records:", len(pending))

# Verify the existing import's ID mapping before saving.
old_map = pd.read_csv(
    "data/processed/slow_zone_id_mapping.csv",
    dtype={"original_mbta_id": str}
) if __import__("pathlib").Path(
    "data/processed/slow_zone_id_mapping.csv"
).exists() else None

if old_map is not None:
    expected = sorted(df["ID"].unique())
    if expected != old_map.sort_values(
        "slow_zone_id"
    )["original_mbta_id"].tolist():
        raise ValueError("Restriction IDs changed. Stopping.")

df.drop(columns=["line_id", "direction_id"]).to_csv(
    "data/processed/slow_zones_2024_2025.csv", index=False
)
ready.to_csv(
    "data/processed/slow_zones_mapped.csv", index=False
)
pending.to_csv(
    "data/processed/slow_zones_pending.csv", index=False
)

print("Preparation complete")

import pandas as pd

df = pd.read_csv(
    "data/processed/slow_zones_combined.csv",
    low_memory=False
)

# Standardize dates
date_columns = [
    "Calendar_Date",
    "Date_Restriction_Reported",
    "Date_Restriction_Cleared"
]

for column in date_columns:
    df[column] = pd.to_datetime(
        df[column], format="mixed", errors="coerce"
    ).dt.strftime("%Y-%m-%d")

# Remove exact duplicates
df = df.drop_duplicates()

# Convert speed limits to numbers
df["speed_limit_mph"] = pd.to_numeric(
    df["Restriction_Speed_MPH"].str.replace(" mph", "", regex=False),
    errors="coerce"
)

# Separate station IDs
stations = df["Loc_GTFS_Stop_ID"].str.split(
    "|", n=1, expand=True, regex=False
)

df["from_station_id"] = stations[0].str.strip()
df["to_station_id"] = stations[1].str.strip()

# Save cleaned data
df.to_csv(
    "data/processed/slow_zones_cleaned.csv",
    index=False
)

print("Cleaning complete")
print("Total rows:", len(df))
print("Unique restriction IDs:", df["ID"].nunique())

import pandas as pd
from pathlib import Path

folder = Path("data/raw/Speed_Restrictions_by_Day")
files = sorted(folder.glob("*.csv"))

data = []

for file in files:
    df = pd.read_csv(file, low_memory=False)
    data.append(df)
    print("Loaded:", file.name)

combined = pd.concat(data, ignore_index=True)

combined.to_csv(
    "data/processed/slow_zones_combined.csv",
    index=False
)

print("Files combined:", len(files))
print("Total rows:", len(combined))
print("Total columns:", len(combined.columns))

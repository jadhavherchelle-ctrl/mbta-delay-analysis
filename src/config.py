"""Shared paths and settings."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "data" / "raw"
PROCESSED_DIR = ROOT / "data" / "processed"

SUBWAY_LINES = ["Red", "Orange", "Blue", "Green-B", "Green-C", "Green-D", "Green-E", "Mattapan"]
BOSTON_NOAA_STATION = "GHCND:USW00014739"   # Boston Logan Airport
START_YEAR = 2021
END_YEAR = 2025

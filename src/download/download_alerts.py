"""Download the MBTA Blue Book's annual service-alert archives."""
import argparse
import shutil
import urllib.request
import zipfile
from pathlib import Path

from src.config import RAW_DIR

ARCHIVE_ITEMS = {
    2024: "f960d5089e164fb8b6c6936c70719d72",
    2025: "ef115f7cf6684360b040b6d1d033eff0",
}
ARCHIVE_URL = "https://www.arcgis.com/sharing/rest/content/items/{item_id}/data"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--force", action="store_true", help="replace existing archives")
    parser.add_argument(
        "--output-dir",
        default=RAW_DIR / "alerts",
        type=Path,
        help="directory for the downloaded annual ZIP files",
    )
    args = parser.parse_args()

    args.output_dir.mkdir(parents=True, exist_ok=True)

    for year, item_id in ARCHIVE_ITEMS.items():
        archive_path = args.output_dir / f"Alerts_{year}.zip"
        if archive_path.exists() and not args.force:
            print("Already downloaded:", archive_path.name)
            continue

        temporary_path = archive_path.with_suffix(".partial")
        request = urllib.request.Request(
            ARCHIVE_URL.format(item_id=item_id),
            headers={"User-Agent": "mbta-delay-analysis/1.0"},
        )
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                with temporary_path.open("wb") as target:
                    shutil.copyfileobj(response, target)

            with zipfile.ZipFile(temporary_path) as archive:
                csv_files = [name for name in archive.namelist() if name.lower().endswith(".csv")]
                if len(csv_files) != 12:
                    raise ValueError(
                        f"Expected 12 monthly CSVs in {archive_path.name}, found {len(csv_files)}"
                    )
                bad_member = archive.testzip()
                if bad_member is not None:
                    raise ValueError(f"Corrupt archive member: {bad_member}")

            temporary_path.replace(archive_path)
        finally:
            if temporary_path.exists():
                temporary_path.unlink()
        print("Downloaded:", archive_path.name)


if __name__ == "__main__":
    main()

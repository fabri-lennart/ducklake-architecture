"""Read the current trips snapshot in this append-only demo with SQLite and Polars."""
import sqlite3
import sys
from pathlib import Path

import polars as pl

# Polars renders tables with Unicode characters.
sys.stdout.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "catalog.sqlite"
TRIPS_DIRECTORY = ROOT / "data" / "main" / "trips"

connection = sqlite3.connect(f"{CATALOG.as_uri()}?mode=ro", uri=True)

(table_id,) = connection.execute(
    "SELECT table_id FROM ducklake_table "
    "WHERE table_name = 'trips' AND end_snapshot IS NULL"
).fetchone()

(snapshot_id,) = connection.execute(
    "SELECT max(snapshot_id) FROM ducklake_snapshot"
).fetchone()

data_files = connection.execute(
    """
    SELECT path, record_count, file_size_bytes
    FROM ducklake_data_file
    WHERE table_id = ?
      AND begin_snapshot <= ?
      AND (end_snapshot IS NULL OR end_snapshot > ?)
    ORDER BY data_file_id
    """,
    (table_id, snapshot_id, snapshot_id),
).fetchall()
connection.close()

print(f"Snapshot {snapshot_id}")
print(f"The SQLite catalog lists {len(data_files)} Parquet files for trips.\n")
catalog_rows = total_bytes = 0
paths = []
for path, row_count, file_size in data_files:
    full_path = TRIPS_DIRECTORY / path
    status = "OK" if full_path.exists() else "MISSING"
    print(f"  [{status}] {row_count:>9,} rows  {file_size / 1e6:>7.1f} MB  {path}")
    paths.append(full_path)
    catalog_rows += row_count
    total_bytes += file_size
print(f"\nCatalog total: {catalog_rows:,} rows, {total_bytes / 1e6:.1f} MB")

trips = pl.scan_parquet(paths)
parquet_rows = trips.select(pl.len()).collect().item()
print(f"Polars total:  {parquet_rows:,} rows")
print(f"Counts match:  {catalog_rows == parquet_rows}\n")

print("Average trip total and tip by month")
monthly_totals = (
    trips.group_by("pickup_year", "pickup_month")
    .agg(
        pl.len().alias("trip_count"),
        pl.col("total").mean().round(2).alias("avg_total"),
        pl.col("tip").mean().round(2).alias("avg_tip"),
    )
    .sort("pickup_year", "pickup_month")
    .collect()
)
print(monthly_totals)

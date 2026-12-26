#!/usr/bin/env bash
# Download NYC TLC yellow taxi trip records and zone lookup data.
set -euo pipefail
mkdir -p raw
BASE="https://d37ci6vzurychx.cloudfront.net"

for month in 2024-01 2024-02 2024-03; do
    destination="raw/yellow_tripdata_${month}.parquet"
    if [ -f "$destination" ]; then
        echo "Already downloaded $destination"
        continue
    fi
    echo "Downloading trips for $month..."
    curl -sSf --max-time 900 -o "$destination" "${BASE}/trip-data/yellow_tripdata_${month}.parquet"
done

if [ ! -f raw/taxi_zone_lookup.csv ]; then
    echo "Downloading taxi zones..."
    curl -sSf --max-time 120 -o raw/taxi_zone_lookup.csv "${BASE}/misc/taxi_zone_lookup.csv"
fi

echo
ls -lh raw/

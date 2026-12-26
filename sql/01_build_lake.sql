-- Create the DuckLake catalog and tables for the NYC taxi dataset.

INSTALL ducklake; INSTALL sqlite;
LOAD ducklake;    LOAD sqlite;

-- Run from the repository root so these relative paths resolve correctly.
ATTACH 'ducklake:sqlite:catalog.sqlite' AS lake (
    DATA_PATH 'data/',
    DATA_INLINING_ROW_LIMIT 0  -- Store table rows in Parquet.
);
USE lake;

CREATE TABLE zones AS
SELECT
    LocationID::INTEGER AS zone_id,
    Borough             AS borough,
    Zone                AS zone_name,
    service_zone
FROM read_csv('raw/taxi_zone_lookup.csv', header = true);

CREATE TABLE trips (
    pickup_at        TIMESTAMP,
    dropoff_at       TIMESTAMP,
    pickup_year      SMALLINT,
    pickup_month     TINYINT,
    pickup_zone_id   INTEGER,
    dropoff_zone_id  INTEGER,
    passengers       TINYINT,
    miles            DOUBLE,
    payment_type     TINYINT,
    fare             DECIMAL(10,2),
    tip              DECIMAL(10,2),
    tolls            DECIMAL(10,2),
    total            DECIMAL(10,2)
);

-- Partition before loading trips because this applies to future writes.
ALTER TABLE trips SET PARTITIONED BY (pickup_year, pickup_month);

SELECT 'Lake created. Run sql/02_load_months.sql next.' AS status;

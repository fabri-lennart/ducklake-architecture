-- Load each month in a separate transaction so each gets its own snapshot.

LOAD ducklake; LOAD sqlite;
ATTACH 'ducklake:sqlite:catalog.sqlite' AS lake;
USE lake;

CREATE OR REPLACE TEMP MACRO read_month(file_path, start_date, end_date) AS TABLE
SELECT
    tpep_pickup_datetime                 AS pickup_at,
    tpep_dropoff_datetime                AS dropoff_at,
    year(tpep_pickup_datetime)::SMALLINT AS pickup_year,
    month(tpep_pickup_datetime)::TINYINT AS pickup_month,
    PULocationID::INTEGER                AS pickup_zone_id,
    DOLocationID::INTEGER                AS dropoff_zone_id,
    passenger_count::TINYINT             AS passengers,
    trip_distance::DOUBLE                AS miles,
    payment_type::TINYINT                AS payment_type,
    fare_amount::DECIMAL(10,2)           AS fare,
    tip_amount::DECIMAL(10,2)            AS tip,
    tolls_amount::DECIMAL(10,2)          AS tolls,
    total_amount::DECIMAL(10,2)          AS total
FROM read_parquet(file_path)
-- Some source records fall outside their file's month.
WHERE tpep_pickup_datetime >= start_date
  AND tpep_pickup_datetime <  end_date;

INSERT INTO trips FROM read_month('raw/yellow_tripdata_2024-01.parquet', DATE '2024-01-01', DATE '2024-02-01');
INSERT INTO trips FROM read_month('raw/yellow_tripdata_2024-02.parquet', DATE '2024-02-01', DATE '2024-03-01');
INSERT INTO trips FROM read_month('raw/yellow_tripdata_2024-03.parquet', DATE '2024-03-01', DATE '2024-04-01');

SELECT pickup_year, pickup_month, count(*) AS trip_count
FROM trips GROUP BY ALL ORDER BY ALL;

-- Query the NYC taxi dataset through DuckLake.
LOAD ducklake; LOAD sqlite;
ATTACH 'ducklake:sqlite:catalog.sqlite' AS lake;
USE lake;

.print '=== Ten busiest NYC taxi routes (Q1 2024) ==='
SELECT  zo.zone_name AS pickup_zone, zd.zone_name AS dropoff_zone,
        count(*) AS trip_count,
        round(avg(miles), 2) AS avg_miles,
        round(avg(total), 2) AS avg_total
FROM trips t
JOIN zones zo ON zo.zone_id = t.pickup_zone_id
JOIN zones zd ON zd.zone_id = t.dropoff_zone_id
GROUP BY ALL ORDER BY trip_count DESC LIMIT 10;

.print '=== Average card tips by pickup borough ==='
SELECT  z.borough,
        count(*) AS trip_count,
        round(avg(tip), 2) AS avg_tip,
        round(100 * avg(tip / nullif(fare, 0)), 1) AS avg_tip_pct_of_fare
FROM trips t JOIN zones z ON z.zone_id = t.pickup_zone_id
WHERE t.payment_type = 1 AND t.fare > 0
GROUP BY ALL ORDER BY trip_count DESC;

.print '=== Trips by pickup hour ==='
SELECT  hour(pickup_at) AS pickup_hour, count(*) AS trip_count,
        bar(count(*), 0, 700000, 40) AS chart
FROM trips GROUP BY ALL ORDER BY pickup_hour;

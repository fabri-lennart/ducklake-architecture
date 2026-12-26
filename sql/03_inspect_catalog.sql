-- Inspect DuckLake metadata directly in SQLite.

LOAD sqlite;
ATTACH 'catalog.sqlite' AS meta (TYPE sqlite, READ_ONLY);

.print '=== Metadata tables ==='
SELECT count(*) AS metadata_table_count FROM duckdb_tables() WHERE database_name = 'meta';

.print '=== Parquet files and snapshot ranges ==='
SELECT data_file_id, table_id, begin_snapshot, end_snapshot,
       record_count, file_size_bytes, row_group_count, path
FROM meta.ducklake_data_file ORDER BY data_file_id;

.print '=== Partition values ==='
SELECT v.data_file_id, v.partition_key_index,
       col.column_name, v.partition_value
FROM meta.ducklake_file_partition_value v
JOIN meta.ducklake_partition_column pc
  ON pc.table_id = v.table_id AND pc.partition_key_index = v.partition_key_index
JOIN meta.ducklake_column col
  ON col.column_id = pc.column_id AND col.table_id = pc.table_id
 AND col.end_snapshot IS NULL
ORDER BY v.data_file_id, v.partition_key_index;

.print '=== File statistics for pruning ==='
SELECT s.data_file_id, c.column_name, s.min_value, s.max_value, s.null_count
FROM meta.ducklake_file_column_stats s
JOIN meta.ducklake_column c ON c.column_id = s.column_id AND c.table_id = s.table_id
WHERE c.column_name IN ('pickup_at', 'total', 'miles') AND c.end_snapshot IS NULL
ORDER BY s.data_file_id, c.column_name;

.print '=== Current trips schema ==='
SELECT c.column_order, c.column_name, c.column_type, c.begin_snapshot, c.end_snapshot
FROM meta.ducklake_column c
JOIN meta.ducklake_table t ON t.table_id = c.table_id
WHERE t.table_name = 'trips' AND c.end_snapshot IS NULL
ORDER BY c.column_order;

.print '=== Snapshot history ==='
SELECT snapshot_id, snapshot_time, schema_version FROM meta.ducklake_snapshot ORDER BY snapshot_id;

-- Open catalog.sqlite in a SQLite client and run one statement at a time.
-- The catalog stores metadata. The Parquet files under data/ store the rows.

-- 1. See the catalog settings, including the data root and format version.
-- The rows with NULL scope apply to the whole catalog.
SELECT key, value, scope, scope_id
FROM ducklake_metadata
ORDER BY key;

-- 2. Find the current tables and their directory names.
-- schema_id links each table to its schema, and table_id identifies the table.
SELECT s.schema_name, s.path AS schema_path,
       t.table_id, t.table_name, t.path AS table_path
FROM ducklake_table AS t
JOIN ducklake_schema AS s ON s.schema_id = t.schema_id
WHERE s.end_snapshot IS NULL AND t.end_snapshot IS NULL
ORDER BY t.table_id;

-- 3. Use each table ID to find its current columns and types.
-- A NULL end_snapshot means the column definition is still active.
SELECT t.table_name, c.table_id, c.column_order, c.column_name, c.column_type
FROM ducklake_column AS c
JOIN ducklake_table AS t ON t.table_id = c.table_id
WHERE t.end_snapshot IS NULL AND c.end_snapshot IS NULL
ORDER BY c.table_id, c.column_order;

-- 4. List the versions that can be referenced by begin_snapshot.
-- snapshot_id orders commits. schema_version tracks changes to definitions.
SELECT snapshot_id, snapshot_time, schema_version
FROM ducklake_snapshot
ORDER BY snapshot_id;

-- 5. Join the active files to their tables and build the Parquet paths.
-- This demo stores schema, table, and file paths relative to their parent paths.
-- File IDs connect each Parquet file to its partition values and statistics.
SELECT t.table_name, f.table_id, f.data_file_id, f.begin_snapshot,
       f.record_count, f.path AS stored_file_path,
       m.value || s.path || t.path || f.path AS parquet_path
FROM ducklake_data_file AS f
JOIN ducklake_table AS t ON t.table_id = f.table_id
JOIN ducklake_schema AS s ON s.schema_id = t.schema_id
CROSS JOIN ducklake_metadata AS m
WHERE m.key = 'data_path' AND m.scope IS NULL
  AND s.end_snapshot IS NULL
  AND t.end_snapshot IS NULL
  AND f.end_snapshot IS NULL
ORDER BY f.data_file_id;

-- 6. Read the change summary for each snapshot.
-- Compare snapshots 2 and 3 with 4 through 6 to see when trips was created,
-- when it was partitioned, and when rows were added.
SELECT s.snapshot_id, s.schema_version, c.changes_made
FROM ducklake_snapshot AS s
LEFT JOIN ducklake_snapshot_changes AS c ON c.snapshot_id = s.snapshot_id
ORDER BY s.snapshot_id;

-- 7. See which schema versions apply to each table and when they began.
-- A data write can advance snapshot_id while reusing an existing schema version.
SELECT t.table_name, v.begin_snapshot, v.schema_version
FROM ducklake_schema_versions AS v
JOIN ducklake_table AS t ON t.table_id = v.table_id
WHERE t.end_snapshot IS NULL
ORDER BY v.begin_snapshot, v.table_id;

-- 8. See which trips files belonged to snapshot 5.
-- begin_snapshot is inclusive and end_snapshot is exclusive.
-- Try changing 5 to 6 and look for the March file.
WITH target_snapshot(snapshot_id) AS (VALUES (5))
SELECT snap.snapshot_id, f.data_file_id, f.path, f.record_count
FROM target_snapshot AS snap
JOIN ducklake_data_file AS f
  ON f.begin_snapshot <= snap.snapshot_id
 AND (f.end_snapshot IS NULL OR snap.snapshot_id < f.end_snapshot)
JOIN ducklake_table AS t
  ON t.table_id = f.table_id
 AND t.begin_snapshot <= snap.snapshot_id
 AND (t.end_snapshot IS NULL OR snap.snapshot_id < t.end_snapshot)
WHERE t.table_name = 'trips'
ORDER BY f.data_file_id;

-- 9. Find the active partition definition and its ordered keys.
-- partition_id identifies the definition. The key index identifies a field in it.
SELECT t.table_name, p.partition_id, p.begin_snapshot,
       pc.partition_key_index, c.column_name, pc.transform
FROM ducklake_partition_info AS p
JOIN ducklake_table AS t ON t.table_id = p.table_id
JOIN ducklake_partition_column AS pc
  ON pc.partition_id = p.partition_id AND pc.table_id = p.table_id
JOIN ducklake_column AS c
  ON c.table_id = pc.table_id AND c.column_id = pc.column_id
WHERE p.end_snapshot IS NULL AND t.end_snapshot IS NULL AND c.end_snapshot IS NULL
ORDER BY p.table_id, pc.partition_key_index;

-- 10. Read the partition values stored for each Parquet file.
-- File 3 has pickup_year 2024 and pickup_month 3. The catalog can use these
-- values to pick the March file before DuckDB opens the Parquet data.
SELECT f.data_file_id, c.column_name, v.partition_value
FROM ducklake_data_file AS f
JOIN ducklake_file_partition_value AS v
  ON v.data_file_id = f.data_file_id AND v.table_id = f.table_id
JOIN ducklake_partition_column AS pc
  ON pc.table_id = f.table_id AND pc.partition_id = f.partition_id
 AND pc.partition_key_index = v.partition_key_index
JOIN ducklake_column AS c
  ON c.table_id = pc.table_id AND c.column_id = pc.column_id
WHERE f.end_snapshot IS NULL AND c.end_snapshot IS NULL
ORDER BY f.data_file_id, v.partition_key_index;

-- 11. Inspect column statistics for March's file.
-- Bounds help DuckDB skip files that cannot match a filter. The catalog stores
-- the bounds as text, so cast them before doing numeric comparisons in SQLite.
SELECT s.data_file_id, c.column_name, s.min_value, s.max_value,
       s.min_is_exact, s.max_is_exact, s.null_count
FROM ducklake_file_column_stats AS s
JOIN ducklake_column AS c
  ON c.table_id = s.table_id AND c.column_id = s.column_id
WHERE s.data_file_id = 3 AND c.end_snapshot IS NULL
ORDER BY c.column_order;

-- 12. Inspect column statistics for the whole trips table.
-- Compare the bounds for pickup_at with those for the March file above.
SELECT t.table_name, c.column_name, s.min_value, s.max_value, s.contains_null
FROM ducklake_table_column_stats AS s
JOIN ducklake_table AS t ON t.table_id = s.table_id
JOIN ducklake_column AS c
  ON c.table_id = s.table_id AND c.column_id = s.column_id
WHERE t.table_name = 'trips' AND t.end_snapshot IS NULL AND c.end_snapshot IS NULL
ORDER BY c.column_order;

-- 13. Compare the catalog's table totals with its active-file totals.
-- They match in this demo. Table statistics can be approximate, and other
-- catalogs can also have delete files or inlined rows that affect the comparison.
SELECT t.table_name, s.record_count AS catalog_rows,
       count(f.data_file_id) AS active_files,
       coalesce(sum(f.record_count), 0) AS rows_in_active_files
FROM ducklake_table AS t
LEFT JOIN ducklake_table_stats AS s ON s.table_id = t.table_id
LEFT JOIN ducklake_data_file AS f
  ON f.table_id = t.table_id AND f.end_snapshot IS NULL
WHERE t.end_snapshot IS NULL
GROUP BY t.table_id, t.table_name, s.record_count
ORDER BY t.table_id;

-- 14. Browse all 29 catalog tables. Copy a count_sql or preview_sql cell and
-- execute it as its own query. PRAGMA table_info('ducklake_delete_file'), for
-- example, shows the columns of a table even when it has no rows.
--
-- The remaining tables have no rows in this demo. Their names point to the
-- features they track:
--   File lifecycle: ducklake_delete_file, ducklake_files_scheduled_for_deletion
--   Inline rows: ducklake_inlined_data_tables
--   Field mapping: ducklake_column_mapping, ducklake_name_mapping
--   Variant column stats: ducklake_file_variant_stats
--   Sort definitions: ducklake_sort_info, ducklake_sort_expression
--   Views and macros: ducklake_view, ducklake_macro, ducklake_macro_impl,
--     ducklake_macro_parameters
--   Tags: ducklake_tag, ducklake_column_tag, ducklake_view_column_tag
SELECT name AS catalog_table,
       printf('SELECT count(*) FROM "%w";', name) AS count_sql,
       printf('SELECT * FROM "%w" LIMIT 10;', name) AS preview_sql
FROM sqlite_schema
WHERE type = 'table' AND name GLOB 'ducklake_*'
ORDER BY name;

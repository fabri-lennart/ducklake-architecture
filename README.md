# DuckLake and other lakehouse formats

DuckLake is a table format that stores data in Parquet and tracks table versions in a SQL catalog. This project uses NYC taxi trips to show how that works, how other formats track the same information, and when each setup makes sense.

[Open the interactive DuckLake architecture diagram](architecture-diagram/DuckLake_Architecture.html). From a local checkout, open the HTML file directly in your browser.

## How DuckLake reads March trips

The demo uses 9,554,722 trips from January through March 2024. DuckDB uses the catalog to find which files belong to the current snapshot and match the March partition. [NYC TLC Trip Record Data](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page)

```mermaid
%%{init: {
    "theme": "base",
    "fontFamily": "Arial",
    "themeVariables": {"fontFamily": "Arial", "fontSize": "15px", "primaryColor": "#ffffff", "primaryBorderColor": "#37342f", "primaryTextColor": "#292622", "lineColor": "#51493e", "edgeLabelBackground": "#fcfbf8", "titleColor": "#292622"},
    "themeCSS": ".cluster rect { rx: 7px; ry: 7px; } .node rect { rx: 4px; ry: 4px; } .cluster-label .nodeLabel { font-weight: bold; }",
    "flowchart": {"curve": "stepAfter", "htmlLabels": true, "nodeSpacing": 20, "rankSpacing": 28}
}}%%
flowchart TB
    subgraph frame[" "]
        subgraph local["Local DuckLake"]
            analyst["Analyst<br/>March revenue query"] --> engine["DuckDB query engine"]
            catalog[("SQLite catalog<br/>Snapshots and paths")]
            files["Parquet files<br/>January to March"]
            engine -.->|"Find March files"| catalog
            engine -->|"Read March only"| files
        end
    end
    style frame fill:#fcfbf8,stroke:none
    style local fill:#f7f5f0,stroke:#80776b,stroke-width:1px,stroke-dasharray:5 4,color:#3e382f
    style engine fill:#ebe5da,stroke:#51493e
```

Dashed arrows show metadata lookups. Solid arrows show query requests and data reads.

## Where other formats keep table metadata

Each format tracks which files belong to a table at a given version. The difference is where a compatible query engine looks up that information.

```mermaid
%%{init: {
    "theme": "base",
    "fontFamily": "Arial",
    "themeVariables": {"fontFamily": "Arial", "fontSize": "15px", "primaryColor": "#ffffff", "primaryBorderColor": "#37342f", "primaryTextColor": "#292622", "lineColor": "#51493e", "titleColor": "#292622"},
    "themeCSS": ".cluster rect { rx: 7px; ry: 7px; } .node rect { rx: 4px; ry: 4px; } .cluster-label .nodeLabel { font-weight: bold; }",
    "flowchart": {"curve": "stepAfter", "htmlLabels": true, "nodeSpacing": 18, "rankSpacing": 28}
}}%%
flowchart LR
    subgraph frame[" "]
        direction LR
        subgraph formats["Table format"]
            duckLake["DuckLake"]
            iceberg["Apache Iceberg"]
            deltaLake["Delta Lake"]
            hudi["Apache Hudi"]
        end
        subgraph metadata["Metadata source"]
            sqlCatalog["SQL catalog tables"]
            manifests["Catalog pointer to JSON<br/>metadata and manifests"]
            deltaLog["_delta_log<br/>JSON commits, checkpoints"]
            timeline["Timeline under .hoodie"]
        end
        duckLake -.-> sqlCatalog
        iceberg -.-> manifests
        deltaLake -.-> deltaLog
        hudi -.-> timeline
    end
    style frame fill:#fcfbf8,stroke:none
    style formats fill:#f7f5f0,stroke:#80776b,stroke-width:1px,stroke-dasharray:5 4,color:#3e382f
    style metadata fill:#f7f5f0,stroke:#80776b,stroke-width:1px,stroke-dasharray:5 4,color:#3e382f
    style duckLake fill:#ebe5da,stroke:#51493e
    style sqlCatalog fill:#ebe5da,stroke:#51493e
```

[DuckLake specification](https://ducklake.select/docs/stable/specification/introduction) · [Iceberg specification](https://iceberg.apache.org/spec/) · [Delta Lake protocol](https://github.com/delta-io/delta/blob/master/PROTOCOL.md) · [Hudi timeline](https://hudi.apache.org/docs/timeline/)

## Match the setup to the workload

```mermaid
%%{init: {
    "theme": "base",
    "fontFamily": "Arial",
    "themeVariables": {"fontFamily": "Arial", "fontSize": "15px", "primaryColor": "#ffffff", "primaryBorderColor": "#37342f", "primaryTextColor": "#292622", "lineColor": "#51493e", "titleColor": "#292622"},
    "themeCSS": ".cluster rect { rx: 7px; ry: 7px; } .node rect { rx: 4px; ry: 4px; } .cluster-label .nodeLabel { font-weight: bold; }",
    "flowchart": {"curve": "stepAfter", "htmlLabels": true, "nodeSpacing": 18, "rankSpacing": 28}
}}%%
flowchart LR
    subgraph frame[" "]
        direction LR
        subgraph jobs["Workload"]
            export["Inspect a monthly<br/>taxi export"]
            reports["Reproduce a report<br/>after fare corrections"]
            dashboards["Serve daily dashboards<br/>to multiple teams"]
        end
        subgraph setups["One way to run it"]
            direct["Direct Parquet<br/>DuckDB scans the export"]
            shared["DuckLake<br/>DuckDB, PostgreSQL,<br/>and Parquet on S3"]
            managed["Managed warehouse<br/>BigQuery native tables"]
        end
        export --> direct
        reports --> shared
        dashboards --> managed
    end
    style frame fill:#fcfbf8,stroke:none
    style jobs fill:#f7f5f0,stroke:#80776b,stroke-width:1px,stroke-dasharray:5 4,color:#3e382f
    style setups fill:#f7f5f0,stroke:#80776b,stroke-width:1px,stroke-dasharray:5 4,color:#3e382f
    style reports fill:#ebe5da,stroke:#51493e
    style shared fill:#ebe5da,stroke:#51493e
```

For a fixed export, DuckDB can query the files directly. DuckLake adds table history, so a corrected fare batch can create a new snapshot while the earlier snapshot remains available for reproducing a report. The local demo uses SQLite. A team running jobs on different machines can share a PostgreSQL catalog and Parquet files in object storage. [DuckLake catalog guide](https://ducklake.select/docs/stable/duckdb/usage/choosing_a_catalog_database)

In a managed warehouse such as BigQuery, the provider operates the query service and native table storage. That fits dashboards where analysts need a shared SQL endpoint and the team wants the platform to operate it. [BigQuery overview](https://docs.cloud.google.com/bigquery/docs/introduction)

Hotdata uses DuckLake in production with the Apache DataFusion query engine. Its applications can create isolated databases on demand, with DuckLake tracking snapshots for Parquet in object storage. [Hotdata's DuckLake integration](https://www.ducklake.select/2026/07/29/bringing-ducklake-to-datafusion/)

## Run the demo

You'll need the DuckDB CLI, Bash, and `curl`. Run the commands from the repository root. The build installs the `ducklake` and `sqlite` extensions. If `catalog.sqlite` and `data/` already contain the loaded demo, start with the catalog walkthrough below.

```bash
bash sql/00_download_data.sh
duckdb -f sql/01_build_lake.sql
duckdb -f sql/02_load_months.sql
duckdb -f sql/04_queries.sql
```

To browse the catalog from a SQLite client, open `catalog.sqlite` and follow the [commented SQL walkthrough](sql/06_explore_catalog_sqlite.sql). Run one statement at a time to trace table definitions, snapshots, partitions, and the Parquet files they refer to.

To see the March file scan, run this in the DuckDB CLI from the repository root.

```sql
LOAD ducklake;
LOAD sqlite;
ATTACH 'ducklake:sqlite:catalog.sqlite' AS lake (READ_ONLY);
EXPLAIN ANALYZE
SELECT sum(total) FROM lake.main.trips
WHERE pickup_year = 2024 AND pickup_month = 3;
```

The plan scans one of the three trip files. The optional Python example uses `sqlite3` to find the current trip files and Polars to read them. Install Polars with `python -m pip install polars`, then run `python sql/05_read_without_duckdb.py`.

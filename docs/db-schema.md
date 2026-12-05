# Database schema

PostgreSQL database `brussels_mobility`, organised in three schemas.

| Schema      | Role |
|-------------|------|
| `staging`   | Raw STIB data, loaded as-is (all columns `TEXT`, real-time responses kept as `JSONB`). |
| `dwh`       | Cleaned star schema (dimensions and facts). |
| `analytics` | Analysis views built on the star schema, read by Power BI. |

## Data flow

```
GTFS timetable         ─► load_gtfs.py        ─┐
                                               ├─►  staging.*  ──(SQL)──►  dwh.*  ──(views)──►  analytics.*  ──►  Power BI
Vehicle Positions API  ─► collect_vehicles.py ─┘
```

## Star schema (`dwh`)

```mermaid
erDiagram
    dim_date ||--o{ fact_scheduled_service : date_key
    dim_hour ||--o{ fact_scheduled_service : hour_key
    dim_line ||--o{ fact_scheduled_service : line_key
    dim_stop ||--o{ fact_scheduled_service : stop_key

    dim_date ||--o{ fact_planned_vehicles : date_key
    dim_hour ||--o{ fact_planned_vehicles : hour_key
    dim_line ||--o{ fact_planned_vehicles : line_key

    dim_date ||--o{ fact_vehicle_snapshot : date_key
    dim_hour ||--o{ fact_vehicle_snapshot : hour_key
    dim_line ||--o{ fact_vehicle_snapshot : line_key
    dim_stop |o--o{ fact_vehicle_snapshot : direction_stop_key

    dim_mode ||--o{ dim_line : mode_key

    fact_scheduled_service {
        int date_key PK
        smallint hour_key PK
        int line_key PK
        int stop_key PK
        smallint direction_id PK
        int departures_count
    }
    fact_planned_vehicles {
        int date_key PK
        smallint hour_key PK
        int line_key PK
        int planned_vehicles
    }
    fact_vehicle_snapshot {
        timestamptz snapshot_at
        int date_key FK
        smallint hour_key FK
        int line_key FK
        int direction_stop_key FK
        int vehicles_count
    }
    dim_date {
        int date_key PK
        date full_date
        text weekday_name
        text day_type
        boolean is_weekend
    }
    dim_hour {
        smallint hour_key PK
        text hour_label
        text day_period
    }
    dim_line {
        int line_key PK
        text route_id
        text line_number
        smallint mode_key FK
        text line_color
    }
    dim_stop {
        int stop_key PK
        text stop_id
        text stop_name
        numeric latitude
        numeric longitude
    }
    dim_mode {
        smallint mode_key PK
        text mode_name
    }
```

## Fact tables

| Table | Source | Grain | Measure |
|-------|--------|-------|---------|
| `fact_scheduled_service` | GTFS timetable | date × hour × line × stop × direction | `departures_count`: planned departures at stops |
| `fact_planned_vehicles` | GTFS timetable | date × hour × line | `planned_vehicles`: trips running at HH:30 |
| `fact_vehicle_snapshot` | Real-time API | snapshot × line × direction | `vehicles_count`: vehicles actually running |

`fact_planned_vehicles` and `fact_vehicle_snapshot` use the **same unit** (vehicles on the network), so planned and actual service can be compared line by line and hour by hour.

## Analysis views (`analytics`)

| View | Answers | SQL techniques |
|------|---------|----------------|
| `v_planned_vs_actual` | How many vehicles actually run compared with the timetable? | CTEs, `UNION`, `LEFT JOIN`, `NULLIF` |
| `v_line_daily_service` | Which lines offer the most service, and their share of their mode? | Window functions `RANK()`, `SUM() OVER (PARTITION BY ...)` |
| `v_hourly_profile` | How does service change between weekdays, Saturdays and Sundays? | Two-level aggregation (sum per day, then average) |
| `v_top_stops` | Which stops are the busiest on a typical weekday? | CTEs, `DENSE_RANK()`, grouping platforms by name |

## Design choices

- **Hourly aggregation** for the timetable: one row per departure would produce tens of millions of rows per month, too heavy for Power BI in Import mode.
- **Surrogate keys** (`*_key`) for joins, STIB identifiers kept as natural keys with a `UNIQUE` constraint.
- **Times after midnight**: GTFS allows times like `25:10:00` for night services. They are moved to the next calendar day during the transformation, so `hour_key` stays between 0 and 23.
- **Planned vehicles at HH:30**: a trip counts as running between its first and last departure. Sampling the middle of the hour gives a figure comparable to the real-time snapshots taken during that hour.
- **Raw JSON kept** in `staging.vehicle_positions_raw`: the API format can be re-parsed later without collecting again.

## Build the database

```bash
createdb brussels_mobility
cd sql
psql -d brussels_mobility -f 00_run_all.sql
```

⚠️ `00_run_all.sql` drops and recreates every table: collected real-time data is lost. Use it only for a fresh install.

Tested on PostgreSQL 16 and 18 (15+ required for `NULLS NOT DISTINCT`).
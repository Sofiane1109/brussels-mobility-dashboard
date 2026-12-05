-- =============================================================
-- 07_analytics_views.sql
-- Ready-to-use views for the Power BI report, in their own
-- schema "analytics". They answer the questions of the README.
-- Safe to re-run (CREATE OR REPLACE).
-- =============================================================

CREATE SCHEMA IF NOT EXISTS analytics;
COMMENT ON SCHEMA analytics IS 'Analysis views on top of the dwh star schema, read by Power BI.';

-- -------------------------------------------------------------
-- 1. Planned vs actual vehicles, per date x hour x line
--    Q3: how many vehicles actually run compared with the timetable?
--    Only hours where the real-time collection ran are kept.
-- -------------------------------------------------------------
CREATE OR REPLACE VIEW analytics.v_planned_vs_actual AS
WITH collected_hours AS (
    -- how many snapshots were taken in each hour
    SELECT date_key, hour_key, count(DISTINCT snapshot_at) AS snapshots
    FROM dwh.fact_vehicle_snapshot
    GROUP BY date_key, hour_key
),
actual AS (
    -- vehicles seen per line, all directions and snapshots summed
    SELECT date_key, hour_key, line_key, sum(vehicles_count) AS vehicles_seen
    FROM dwh.fact_vehicle_snapshot
    GROUP BY date_key, hour_key, line_key
),
line_hours AS (
    -- every line planned OR seen during a collected hour
    SELECT p.date_key, p.hour_key, p.line_key
    FROM dwh.fact_planned_vehicles AS p
    JOIN collected_hours AS c USING (date_key, hour_key)
    UNION
    SELECT date_key, hour_key, line_key FROM actual
)
SELECT
    lh.date_key,
    lh.hour_key,
    lh.line_key,
    c.snapshots,
    COALESCE(p.planned_vehicles, 0)                                         AS planned_vehicles,
    -- average over the hour; a line missing from a snapshot counts as 0
    round(COALESCE(a.vehicles_seen, 0)::NUMERIC / c.snapshots, 1)           AS actual_vehicles,
    round(COALESCE(a.vehicles_seen, 0)::NUMERIC / c.snapshots
          - COALESCE(p.planned_vehicles, 0), 1)                             AS gap_vehicles,
    round(100 * COALESCE(a.vehicles_seen, 0)::NUMERIC / c.snapshots
          / NULLIF(p.planned_vehicles, 0), 1)                               AS pct_of_plan
FROM line_hours AS lh
JOIN collected_hours            AS c USING (date_key, hour_key)
LEFT JOIN dwh.fact_planned_vehicles AS p USING (date_key, hour_key, line_key)
LEFT JOIN actual                AS a USING (date_key, hour_key, line_key);

-- -------------------------------------------------------------
-- 2. Daily service per line, with its rank inside its mode
--    Q1 and Q4: which lines offer the most service? how is it split?
-- -------------------------------------------------------------
CREATE OR REPLACE VIEW analytics.v_line_daily_service AS
WITH per_line AS (
    SELECT
        f.date_key,
        f.line_key,
        l.mode_key,
        sum(f.departures_count)    AS departures,
        count(DISTINCT f.stop_key) AS stops_served,
        min(f.hour_key)            AS first_hour,
        max(f.hour_key)            AS last_hour
    FROM dwh.fact_scheduled_service AS f
    JOIN dwh.dim_line AS l USING (line_key)
    GROUP BY f.date_key, f.line_key, l.mode_key
)
SELECT
    date_key,
    line_key,
    departures,
    stops_served,
    first_hour,
    last_hour,
    RANK() OVER (PARTITION BY date_key, mode_key ORDER BY departures DESC)          AS rank_in_mode,
    round(100.0 * departures / sum(departures) OVER (PARTITION BY date_key, mode_key), 2)
                                                                                     AS pct_of_mode,
    round(100.0 * departures / sum(departures) OVER (PARTITION BY date_key), 2)     AS pct_of_network
FROM per_line;

-- -------------------------------------------------------------
-- 3. Typical hourly profile, per day type and mode
--    Q2: how does service change between weekdays and weekends?
--    Average over all dates of the same day type.
-- -------------------------------------------------------------
CREATE OR REPLACE VIEW analytics.v_hourly_profile AS
WITH per_date AS (
    SELECT
        d.day_type,
        f.date_key,
        f.hour_key,
        l.mode_key,
        sum(f.departures_count) AS departures
    FROM dwh.fact_scheduled_service AS f
    JOIN dwh.dim_date AS d USING (date_key)
    JOIN dwh.dim_line AS l USING (line_key)
    GROUP BY d.day_type, f.date_key, f.hour_key, l.mode_key
)
SELECT
    p.day_type,
    p.hour_key,
    p.mode_key,
    round(avg(p.departures))  AS avg_departures,
    count(*)                  AS days_averaged
FROM per_date AS p
GROUP BY p.day_type, p.hour_key, p.mode_key;

-- -------------------------------------------------------------
-- 4. Busiest stops on a typical weekday
--    Q1: which stops offer the most service?
--    Platforms with the same name are grouped into one stop.
-- -------------------------------------------------------------
CREATE OR REPLACE VIEW analytics.v_top_stops AS
WITH weekday_totals AS (
    SELECT
        s.stop_name,
        f.date_key,
        sum(f.departures_count)    AS departures,
        count(DISTINCT f.line_key) AS lines
    FROM dwh.fact_scheduled_service AS f
    JOIN dwh.dim_stop AS s USING (stop_key)
    JOIN dwh.dim_date AS d USING (date_key)
    WHERE d.day_type = 'Semaine'
    GROUP BY s.stop_name, f.date_key
),
stop_avg AS (
    SELECT
        stop_name,
        round(avg(departures)) AS avg_weekday_departures,
        max(lines)             AS lines_serving
    FROM weekday_totals
    GROUP BY stop_name
),
stop_location AS (
    -- centre of all platforms sharing the same name, for a map visual
    SELECT stop_name, avg(latitude) AS latitude, avg(longitude) AS longitude
    FROM dwh.dim_stop
    GROUP BY stop_name
)
SELECT
    a.stop_name,
    a.avg_weekday_departures,
    a.lines_serving,
    round(loc.latitude, 6)  AS latitude,
    round(loc.longitude, 6) AS longitude,
    DENSE_RANK() OVER (ORDER BY a.avg_weekday_departures DESC) AS stop_rank
FROM stop_avg AS a
JOIN stop_location AS loc USING (stop_name);
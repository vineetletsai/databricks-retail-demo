-- =====================================================================
-- Silver · Merchandise planning
-- =====================================================================

CREATE OR REFRESH MATERIALIZED VIEW silver.range_plan (
  CONSTRAINT keys_present      EXPECT (location_id IS NOT NULL AND sku IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT exit_after_launch EXPECT (exit_date > launch_date)
)
COMMENT 'Range plan, as of the latest delivery: which SKUs each store is planned to carry, with launch date, exit date and the date stock was first received at the store. A SKU not in a store''s range plan should not be sent there. Source: bronze.range_plan.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'planning')
AS SELECT
  store_id                                             AS location_id,
  sku,
  CAST(try_cast(launch_date    AS TIMESTAMP) AS DATE)  AS launch_date,
  CAST(try_cast(exit_date      AS TIMESTAMP) AS DATE)  AS exit_date,
  CAST(try_cast(first_received AS TIMESTAMP) AS DATE)  AS first_received_date,
  try_cast(delivery_date AS DATE)                      AS as_of_date
FROM bronze.range_plan
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.range_plan)
QUALIFY ROW_NUMBER() OVER (PARTITION BY store_id, sku ORDER BY _ingested_at DESC) = 1;

CREATE OR REFRESH MATERIALIZED VIEW silver.store_tier (
  CONSTRAINT key_present EXPECT (location_id IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT valid_tier  EXPECT (tier BETWEEN 1 AND 3)
)
COMMENT 'Planning tier per store, as of the latest delivery: 1 = highest priority when stock is scarce, 3 = lowest. Source: bronze.store_tier.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'planning')
AS SELECT
  store_id                        AS location_id,
  try_cast(tier AS INT)           AS tier,
  try_cast(delivery_date AS DATE) AS as_of_date
FROM bronze.store_tier
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.store_tier)
QUALIFY ROW_NUMBER() OVER (PARTITION BY store_id ORDER BY _ingested_at DESC) = 1;

-- UNPIVOT: one wide row (jan ... dec) becomes 12 rows (month_num, demand_index)
CREATE OR REFRESH MATERIALIZED VIEW silver.season_calendar (
  CONSTRAINT valid_month EXPECT (month_num BETWEEN 1 AND 12) ON VIOLATION DROP ROW,
  CONSTRAINT valid_index EXPECT (demand_index > 0)
)
COMMENT 'Seasonal demand index per season, climate zone and calendar month, as of the latest delivery. 1.00 = an average month; 1.28 = 28% above average demand. Used to adjust forecasts for seasonality. Source: bronze.season_calendar.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'planning')
AS SELECT
  season,
  climate_zone,
  CAST(array_position(array('jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'), month_name) AS INT) AS month_num,
  try_cast(demand_index AS DECIMAL(4,2)) AS demand_index,
  try_cast(delivery_date AS DATE)        AS as_of_date
FROM (
  SELECT season, climate_zone, delivery_date, jan, feb, mar, apr, may, jun, jul, aug, sep, oct, nov, dec
  FROM bronze.season_calendar
  WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.season_calendar)
)
UNPIVOT (demand_index FOR month_name IN (jan, feb, mar, apr, may, jun, jul, aug, sep, oct, nov, dec));

CREATE OR REFRESH MATERIALIZED VIEW silver.planning_parameter (
  CONSTRAINT key_present EXPECT (parameter_name IS NOT NULL) ON VIOLATION DROP ROW
)
COMMENT 'Planning parameters and business rules, as of the latest delivery: thresholds such as excess cover days, dead-stock days, forecast horizon and healthy stock ranges. value_numeric is filled when the value is a single number; JSON values stay as text in parameter_value and can be read with JSON path syntax (e.g. parameter_value:stores). Source: bronze.planning_parameter.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'planning')
AS SELECT
  setting                                AS parameter_name,
  value                                  AS parameter_value,
  try_cast(value AS DOUBLE)              AS value_numeric,
  value RLIKE '^\\s*[\\[{]'              AS value_is_json,
  meaning                                AS description,
  try_cast(delivery_date AS DATE)        AS as_of_date
FROM bronze.planning_parameter
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.planning_parameter)
QUALIFY ROW_NUMBER() OVER (PARTITION BY setting ORDER BY _ingested_at DESC) = 1;
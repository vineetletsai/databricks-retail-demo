-- =====================================================================
-- Silver · Logistics
-- =====================================================================

CREATE OR REFRESH MATERIALIZED VIEW silver.route (
  CONSTRAINT keys_present EXPECT (location_id IS NOT NULL AND route_id IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT positive_cost EXPECT (vehicle_cost_per_run > 0)
)
COMMENT 'Delivery routes, as of the latest delivery: the regional run serving each store, the days the run operates, the stop order on the run, and the vehicle cost per run in THB. Transfers between stores on the same route can share a run. Source: bronze.route.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'logistics')
AS SELECT
  store_id                                         AS location_id,
  route_id,
  route_name,
  split(run_day, ' / ')                            AS run_days,
  try_cast(vehicle_cost_per_run AS DECIMAL(10,2))  AS vehicle_cost_per_run,
  try_cast(stop_order AS INT)                      AS stop_order,
  try_cast(delivery_date AS DATE)                  AS as_of_date
FROM bronze.route
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.route)
QUALIFY ROW_NUMBER() OVER (PARTITION BY store_id ORDER BY _ingested_at DESC) = 1;
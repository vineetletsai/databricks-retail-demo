-- =====================================================================
-- Gold · Inventory position (current)
-- One row per location x SKU: available stock, demand, cover, status,
-- and the need / surplus quantities that drive rebalancing.
-- =====================================================================

CREATE OR REFRESH MATERIALIZED VIEW gold.inventory_position (
  as_of_date               DATE          COMMENT 'Date of the stock position: the latest stock snapshot. Sales averages use the 28 days up to and including this date.',
  location_id              STRING        NOT NULL COMMENT 'Store or DC. Joins to dim_location.location_id.',
  sku                      STRING        NOT NULL COMMENT 'Product. Joins to dim_product.sku.',
  on_hand_qty              INT           COMMENT 'Pairs physically on hand, including damaged and reserved pairs.',
  damaged_qty              INT           COMMENT 'Pairs on hand that are damaged and cannot be sold.',
  reserved_qty             INT           COMMENT 'Pairs on hand that are reserved (e.g. for customer orders) and not free to sell or move.',
  available_qty            INT           COMMENT 'Pairs available to sell or transfer: on hand minus damaged minus reserved.',
  inbound_qty              INT           COMMENT 'Pairs already on their way to this location (open purchase orders or transfers).',
  units_sold_28d           INT           COMMENT 'Net pairs sold in the last 28 days. For the DC: total sold across all stores (the demand the DC supplies).',
  avg_daily_sales_28d      DECIMAL(10,3) COMMENT 'Average pairs sold per day over the last 28 days.',
  days_of_cover            DECIMAL(10,1) COMMENT 'How many days the available stock lasts at the recent sales rate: available_qty / avg_daily_sales_28d. Empty when there were no sales in the last 28 days.',
  last_sale_date           DATE          COMMENT 'Most recent day with a sale of this SKU at this location (for the DC: at any store).',
  days_since_last_sale     INT           COMMENT 'Days between the last sale and the as-of date. Empty if never sold.',
  is_in_range_plan         BOOLEAN       COMMENT 'True when the location is planned to carry this SKU. Always true for the DC.',
  target_min_days          INT           COMMENT 'Minimum healthy cover in days (stores 30, DC 15), from the business planning parameters.',
  target_max_days          INT           COMMENT 'Maximum healthy cover in days (stores 50, DC 30), from the business planning parameters.',
  stock_status             STRING        COMMENT 'Stock health: Stockout (none available), Low (below minimum cover), Healthy (within target range), Above target (above maximum but below excess), Excess (cover of 110+ days), Dead (no sale in 60+ days), Off-range (stock of a SKU the store does not carry), Not carried.',
  need_qty                 INT           COMMENT 'For Stockout and Low: pairs needed to reach the maximum target cover, after counting inbound stock. Zero otherwise. Note: a Stockout with no recent sales shows zero need until forecasting estimates the lost demand.',
  surplus_qty              INT           COMMENT 'Pairs that could be moved elsewhere. Stores: pairs above maximum target cover (all pairs if Dead or Off-range). DC: pairs above its minimum buffer, available to dispatch to stores.',
  available_value_cost_thb DECIMAL(14,2) COMMENT 'Value of available stock at purchase cost, in Thai baht (THB).',
  surplus_value_cost_thb   DECIMAL(14,2) COMMENT 'Value of surplus stock at purchase cost, in Thai baht (THB). Money tied up in stock that could be moved.',
  CONSTRAINT inventory_position_pk          PRIMARY KEY (location_id, sku),
  CONSTRAINT inventory_position_location_fk FOREIGN KEY (location_id) REFERENCES gold.dim_location(location_id),
  CONSTRAINT inventory_position_product_fk  FOREIGN KEY (sku)         REFERENCES gold.dim_product(sku)
)
COMMENT 'Current inventory position: one row per SKU per location (stores and DC) as of the latest stock snapshot, with available stock, inbound stock, 28-day sales rate, days of cover, stock status against the business targets, and the need and surplus quantities used to recommend stock transfers.'
TBLPROPERTIES ('layer' = 'gold')
AS
WITH as_of AS (
  SELECT MAX(snapshot_date) AS as_of_date FROM silver.stock_snapshot
),
params AS (
  SELECT
    MAX(IF(parameter_name = 'cash_targets',           CAST(parameter_value:stores[0]    AS INT), NULL)) AS store_min_days,
    MAX(IF(parameter_name = 'cash_targets',           CAST(parameter_value:stores[1]    AS INT), NULL)) AS store_max_days,
    MAX(IF(parameter_name = 'cash_targets',           CAST(parameter_value:warehouse[0] AS INT), NULL)) AS dc_min_days,
    MAX(IF(parameter_name = 'cash_targets',           CAST(parameter_value:warehouse[1] AS INT), NULL)) AS dc_max_days,
    MAX(IF(parameter_name = 'excess_cover_days',      CAST(value_numeric AS INT), NULL))                AS excess_cover_days,
    MAX(IF(parameter_name = 'dead_after_days_unsold', CAST(value_numeric AS INT), NULL))                AS dead_after_days
  FROM silver.planning_parameter
),
stock AS (
  SELECT s.location_id, s.sku, s.qty_on_hand AS on_hand_qty
  FROM silver.stock_snapshot s
  JOIN as_of a ON s.snapshot_date = a.as_of_date
),
store_sales AS (
  SELECT f.location_id, f.sku,
         SUM(IF(f.sales_date > date_sub(a.as_of_date, 28), f.net_units, 0)) AS units_28d,
         MAX(IF(f.net_units > 0, f.sales_date, NULL))                       AS last_sale_date
  FROM gold.fct_sales_daily f
  CROSS JOIN as_of a
  WHERE f.sales_date <= a.as_of_date
  GROUP BY f.location_id, f.sku
),
chain_sales AS (
  SELECT sku, SUM(units_28d) AS units_28d, MAX(last_sale_date) AS last_sale_date
  FROM store_sales
  GROUP BY sku
),
inbound AS (
  SELECT location_id, sku, SUM(open_qty) AS inbound_qty
  FROM gold.fct_inbound
  GROUP BY location_id, sku
),
base AS (
  SELECT
    a.as_of_date,
    st.location_id,
    st.sku,
    l.location_type = 'DC'                                                          AS is_dc,
    st.on_hand_qty,
    COALESCE(c.damaged_qty, 0)                                                      AS damaged_qty,
    COALESCE(c.reserved_qty, 0)                                                     AS reserved_qty,
    GREATEST(st.on_hand_qty - COALESCE(c.damaged_qty, 0) - COALESCE(c.reserved_qty, 0), 0) AS available_qty,
    COALESCE(i.inbound_qty, 0)                                                      AS inbound_qty,
    COALESCE(IF(l.location_type = 'DC', cs.units_28d, ss.units_28d), 0)             AS units_28d,
    IF(l.location_type = 'DC', cs.last_sale_date, ss.last_sale_date)                AS last_sale_date,
    l.location_type = 'DC' OR r.sku IS NOT NULL                                     AS is_in_range_plan,
    IF(l.location_type = 'DC', p.dc_min_days, p.store_min_days)                     AS target_min_days,
    IF(l.location_type = 'DC', p.dc_max_days, p.store_max_days)                     AS target_max_days,
    p.excess_cover_days,
    p.dead_after_days,
    pr.cost_price_thb
  FROM stock st
  CROSS JOIN as_of a
  CROSS JOIN params p
  JOIN      silver.location        l  ON l.location_id = st.location_id
  LEFT JOIN silver.stock_condition c  ON c.location_id = st.location_id AND c.sku = st.sku
  LEFT JOIN silver.range_plan      r  ON r.location_id = st.location_id AND r.sku = st.sku
  LEFT JOIN store_sales            ss ON ss.location_id = st.location_id AND ss.sku = st.sku
  LEFT JOIN chain_sales            cs ON cs.sku = st.sku
  LEFT JOIN inbound                i  ON i.location_id = st.location_id AND i.sku = st.sku
  LEFT JOIN gold.dim_product       pr ON pr.sku = st.sku
),
calc AS (
  SELECT *,
         units_28d / 28.0                                    AS avg_daily,
         available_qty / NULLIF(units_28d / 28.0, 0)         AS cover,
         datediff(as_of_date, last_sale_date)                AS days_since
  FROM base
),
classified AS (
  SELECT *,
    CASE
      WHEN NOT is_in_range_plan AND available_qty > 0              THEN 'Off-range'
      WHEN NOT is_in_range_plan                                    THEN 'Not carried'
      WHEN available_qty = 0                                       THEN 'Stockout'
      WHEN days_since IS NULL OR days_since >= dead_after_days     THEN 'Dead'
      WHEN cover IS NULL OR cover >= excess_cover_days             THEN 'Excess'
      WHEN cover < target_min_days                                 THEN 'Low'
      WHEN cover <= target_max_days                                THEN 'Healthy'
      ELSE 'Above target'
    END AS stock_status
  FROM calc
),
quantities AS (
  SELECT *,
    CASE WHEN NOT is_dc AND stock_status IN ('Stockout', 'Low')
         THEN GREATEST(0, CEIL(avg_daily * target_max_days) - available_qty - inbound_qty)
         ELSE 0 END                                                        AS need,
    CASE WHEN is_dc
           THEN GREATEST(0, available_qty - CEIL(avg_daily * target_min_days))
         WHEN stock_status IN ('Dead', 'Off-range')
           THEN available_qty
         WHEN stock_status IN ('Excess', 'Above target')
           THEN GREATEST(0, available_qty - CEIL(avg_daily * target_max_days))
         ELSE 0 END                                                        AS surplus
  FROM classified
)
SELECT
  as_of_date,
  location_id,
  sku,
  on_hand_qty,
  damaged_qty,
  reserved_qty,
  available_qty,
  CAST(inbound_qty AS INT)                                      AS inbound_qty,
  CAST(units_28d AS INT)                                        AS units_sold_28d,
  CAST(avg_daily AS DECIMAL(10,3))                              AS avg_daily_sales_28d,
  CAST(cover AS DECIMAL(10,1))                                  AS days_of_cover,
  last_sale_date,
  days_since                                                    AS days_since_last_sale,
  is_in_range_plan,
  target_min_days,
  target_max_days,
  stock_status,
  CAST(need AS INT)                                             AS need_qty,
  CAST(surplus AS INT)                                          AS surplus_qty,
  CAST(available_qty * cost_price_thb AS DECIMAL(14,2))         AS available_value_cost_thb,
  CAST(surplus * cost_price_thb AS DECIMAL(14,2))               AS surplus_value_cost_thb
FROM quantities;
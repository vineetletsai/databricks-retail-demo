-- =====================================================================
-- Genie example SQL queries (Curated agent: Configure > Examples).
-- Reviewed, parameterised patterns. Each block: title, parameters,
-- usage guidance, SQL. Keep in sync with the agent.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Example 1
-- Title:      What stock is arriving at the DC in the next 2 weeks?
-- Parameter:  days_ahead (Integer) - Days after the latest data date:
--             7 = next week, 14 = next 2 weeks, 28 = next 4 weeks.
-- Usage guidance:
--   Use for questions about stock arriving, inbound, on order or expected
--   deliveries at the DC. Counts forward from the latest data date, never
--   from today's date. Open orders expected before the latest data date
--   are Overdue and must be shown. Give this summary first; list
--   individual SKUs only when asked.
-- ---------------------------------------------------------------------
WITH a AS (
  SELECT MAX(as_of_date) AS as_of FROM fashion_retail_inventory.gold.dim_date
)
SELECT CASE WHEN i.expected_date < a.as_of THEN 'Overdue'
            ELSE concat('Due in next ', :days_ahead, ' days') END AS arrival_status,
       COUNT(DISTINCT i.source_ref)  AS orders,
       COUNT(DISTINCT i.sku)         AS skus,
       SUM(i.open_qty)               AS pairs,
       MIN(i.expected_date)          AS first_expected,
       MAX(i.expected_date)          AS last_expected
FROM fashion_retail_inventory.gold.fct_inbound i
JOIN fashion_retail_inventory.gold.dim_location l ON l.location_id = i.location_id
CROSS JOIN a
WHERE l.location_type = 'DC'
  AND i.expected_date <= date_add(a.as_of, :days_ahead)
GROUP BY ALL
ORDER BY arrival_status DESC;


-- ---------------------------------------------------------------------
-- Example 2
-- Title:      Compare Bangkok stores with regional stores on sales per square foot
-- Parameters: none
-- Usage guidance:
--   Pattern for any sales-per-square-foot (sales density) question, for any
--   grouping: region, store grade, town, or per store. First aggregate sales
--   per store from mv_sales, then join dim_location once per store and divide
--   total sales by total selling area per group. Never sum selling_area_sqft
--   after joining daily sales (fan-out), and never average store ratios.
--   Default period: last 28 days; state the period.
-- ---------------------------------------------------------------------
WITH store_sales AS (
  SELECT store_id, region, MEASURE(net_sales) AS net_sales
  FROM fashion_retail_inventory.gold.mv_sales
  WHERE is_last_28_days
  GROUP BY ALL
)
SELECT s.region,
       COUNT(*)                                               AS stores,
       SUM(s.net_sales)                                       AS net_sales,
       SUM(l.selling_area_sqft)                               AS selling_area_sqft,
       ROUND(SUM(s.net_sales) / SUM(l.selling_area_sqft), 2)  AS net_sales_per_sqft_28d
FROM store_sales s
JOIN fashion_retail_inventory.gold.dim_location l ON l.location_id = s.store_id
GROUP BY s.region
ORDER BY s.region;


-- ---------------------------------------------------------------------
-- Example 3
-- Title:      Which stores should send stock to Chiang Mai?
-- Parameter:  store_name (String) - The receiving store's name,
--             e.g. Chiang Mai, Phuket, Bangkok Silom.
-- Usage guidance:
--   Use for stock transfer / rebalancing / 'where should X get stock from'
--   questions. Policy: fill the receiving store's needs (need_qty > 0, which
--   covers Stockout and Low); supply first from the DC, then from stores on
--   the same delivery route, then from other stores with the most surplus;
--   never allocate more than the need in total across donors. Uses
--   inventory_position at SKU level.
-- ---------------------------------------------------------------------
WITH target AS (
  SELECT location_id, route_id
  FROM fashion_retail_inventory.gold.dim_location
  WHERE location_name = :store_name
),
need AS (
  SELECT p.sku, p.need_qty
  FROM fashion_retail_inventory.gold.inventory_position p
  JOIN target t ON p.location_id = t.location_id
  WHERE p.need_qty > 0
),
donors AS (
  SELECT p.sku, n.need_qty, p.location_id AS donor_id, p.surplus_qty,
         CASE WHEN l.location_type = 'DC'  THEN 0
              WHEN l.route_id = t.route_id THEN 1
              ELSE 2 END AS priority
  FROM fashion_retail_inventory.gold.inventory_position p
  JOIN need n                                       ON n.sku = p.sku
  JOIN fashion_retail_inventory.gold.dim_location l ON l.location_id = p.location_id
  CROSS JOIN target t
  WHERE p.location_id <> t.location_id
    AND p.surplus_qty > 0
),
allocated AS (
  SELECT *,
         LEAST(surplus_qty,
               GREATEST(need_qty - COALESCE(SUM(surplus_qty) OVER (
                   PARTITION BY sku
                   ORDER BY priority, surplus_qty DESC, donor_id
                   ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0), 0)) AS send_qty
  FROM donors
)
SELECT l.location_name   AS send_from,
       l.location_type,
       CASE MIN(a.priority) WHEN 0 THEN 'DC (first source)'
                            WHEN 1 THEN 'Same delivery route'
                            ELSE        'Other store with surplus' END AS source_rule,
       COUNT(*)          AS skus,
       SUM(a.send_qty)   AS pairs_to_send
FROM allocated a
JOIN fashion_retail_inventory.gold.dim_location l ON l.location_id = a.donor_id
WHERE a.send_qty > 0
GROUP BY ALL
ORDER BY MIN(a.priority), pairs_to_send DESC;
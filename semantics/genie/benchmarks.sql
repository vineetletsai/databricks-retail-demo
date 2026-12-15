-- =====================================================================
-- Genie benchmarks: the 10 evaluation questions and their correct SQL.
-- These are the business's official answers. Load them into the
-- Genie Agent: Benchmarks > Add benchmark (Question + SQL Answer).
-- =====================================================================

-- Q1. What were total net sales last month by store?
--     "Last month" = the latest COMPLETE month before the latest data date.
SELECT store_name, MEASURE(net_sales) AS net_sales
FROM fashion_retail_inventory.gold.mv_sales
WHERE month = (SELECT MAX(month_start_date)
               FROM fashion_retail_inventory.gold.dim_date
               WHERE is_complete_month)
GROUP BY ALL
ORDER BY net_sales DESC;

-- Q2. Top 5 styles by units sold in the last 4 weeks
--     Group by style_id: style names repeat across men's and women's styles (fixed 2026-12-15).
SELECT style_id, style_name, gender_category, MEASURE(units_sold) AS pairs_sold
FROM fashion_retail_inventory.gold.mv_sales
WHERE is_last_28_days
GROUP BY ALL
ORDER BY pairs_sold DESC
LIMIT 5;

-- Q3. Which stores have the most stockouts?
--     Count, ranged SKUs and rate: the size of the problem and a fair comparison.
SELECT location_name,
       MEASURE(stockouts)     AS stockouts,
       MEASURE(ranged_skus)   AS ranged_skus,
       MEASURE(stockout_rate) AS stockout_rate
FROM fashion_retail_inventory.gold.mv_inventory
WHERE is_store
GROUP BY ALL
ORDER BY stockouts DESC;

-- Q4. How much money is tied up in excess stock?
SELECT MEASURE(excess_stock_value) AS excess_stock_value
FROM fashion_retail_inventory.gold.mv_inventory;

-- Q5. What is the sell-through rate by category?
SELECT category, MEASURE(sell_through_28d) AS sell_through_28d
FROM fashion_retail_inventory.gold.mv_inventory
GROUP BY ALL
ORDER BY sell_through_28d DESC;

-- Q6. Which sizes run out most often?
-- Q6 review 2026-12-08: Genie omits is_store (DC included) -> rates slightly lower,
--    size ranking identical -> marked Good. Store-scope convention added to instructions.
SELECT size,
       MEASURE(stockout_sku_weeks) AS stockout_sku_weeks,
       MEASURE(ranged_sku_weeks)   AS ranged_sku_weeks,
       MEASURE(stockout_frequency) AS stockout_frequency
FROM fashion_retail_inventory.gold.mv_stock_history
GROUP BY ALL
ORDER BY stockout_frequency DESC;

-- Q7. Show days of cover for Men Running at Chiang Mai
SELECT MEASURE(days_of_cover) AS days_of_cover
FROM fashion_retail_inventory.gold.mv_inventory
WHERE location_name = 'Chiang Mai'
  AND gender_category = 'Men Running';

-- Q8. What stock is arriving at the DC in the next 2 weeks?
--     Counted from the latest data date; open orders already due are shown as overdue.
WITH a AS (
  SELECT MAX(as_of_date) AS as_of FROM fashion_retail_inventory.gold.dim_date
)
SELECT CASE WHEN i.expected_date < a.as_of THEN 'Overdue'
            ELSE 'Due in next 2 weeks' END  AS arrival_status,
       COUNT(DISTINCT i.source_ref)         AS orders,
       SUM(i.open_qty)                      AS pairs
FROM fashion_retail_inventory.gold.fct_inbound i
JOIN fashion_retail_inventory.gold.dim_location l ON l.location_id = i.location_id
CROSS JOIN a
WHERE l.location_type = 'DC'
  AND i.expected_date <= date_add(a.as_of, 14)
GROUP BY ALL
ORDER BY arrival_status DESC;

-- Q9. Compare Bangkok stores with regional stores on sales per square foot
--     Group ratio = total sales / total area (not an average of store ratios), last 28 days.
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

-- Q10. Which stores should send stock to Chiang Mai?
--      Policy: fill Stockout + Low needs; DC first, then stores on the same route,
--      then other stores by most surplus; never allocate more than the need.
WITH target AS (
  SELECT location_id, route_id
  FROM fashion_retail_inventory.gold.dim_location
  WHERE location_name = 'Chiang Mai'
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
  JOIN need n                                      ON n.sku = p.sku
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



-- =====================================================================
-- HELD-OUT benchmarks: same patterns as the example queries, but with
-- different wording and values. They test whether Genie generalises the
-- examples instead of copying them. Never add these as examples.
-- =====================================================================

-- H1. What is on order for the warehouse over the next week?
WITH a AS (
  SELECT MAX(as_of_date) AS as_of FROM fashion_retail_inventory.gold.dim_date
)
SELECT CASE WHEN i.expected_date < a.as_of THEN 'Overdue'
            ELSE 'Due in next 7 days' END  AS arrival_status,
       COUNT(DISTINCT i.source_ref)        AS orders,
       SUM(i.open_qty)                     AS pairs
FROM fashion_retail_inventory.gold.fct_inbound i
JOIN fashion_retail_inventory.gold.dim_location l ON l.location_id = i.location_id
CROSS JOIN a
WHERE l.location_type = 'DC'
  AND i.expected_date <= date_add(a.as_of, 7)
GROUP BY ALL
ORDER BY arrival_status DESC;

-- H2. Sales per square foot by store grade
WITH store_sales AS (
  SELECT store_id, store_grade, MEASURE(net_sales) AS net_sales
  FROM fashion_retail_inventory.gold.mv_sales
  WHERE is_last_28_days
  GROUP BY ALL
)
SELECT s.store_grade,
       COUNT(*)                                               AS stores,
       ROUND(SUM(s.net_sales) / SUM(l.selling_area_sqft), 2)  AS net_sales_per_sqft_28d
FROM store_sales s
JOIN fashion_retail_inventory.gold.dim_location l ON l.location_id = s.store_id
GROUP BY s.store_grade
ORDER BY s.store_grade;

-- H3. Where should Phuket get stock from?
WITH target AS (
  SELECT location_id, route_id
  FROM fashion_retail_inventory.gold.dim_location
  WHERE location_name = 'Phuket'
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
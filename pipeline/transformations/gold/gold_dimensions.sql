-- =====================================================================
-- Gold · Dimensions
-- Business-facing tables: full column comments and primary keys.
-- =====================================================================

CREATE OR REFRESH MATERIALIZED VIEW gold.dim_date (
  calendar_date     DATE         NOT NULL COMMENT 'Calendar day. Primary key: facts join on their date column, e.g. fct_sales_daily.sales_date.',
  day_of_week_num   INT          COMMENT 'Day of week, ISO numbering: 1 = Monday ... 7 = Sunday.',
  day_name          STRING       COMMENT 'Day name, e.g. Monday.',
  is_weekend        BOOLEAN      COMMENT 'True on Saturday and Sunday.',
  week_start_date   DATE         COMMENT 'Monday of the week this day belongs to. Weeks run Monday to Sunday; stock snapshots are taken on Mondays.',
  iso_week_num      INT          COMMENT 'ISO week number of the year (1-53).',
  month_num         INT          COMMENT 'Calendar month number: 1 = January ... 12 = December.',
  month_name        STRING       COMMENT 'Month name, e.g. November.',
  month_start_date  DATE         COMMENT 'First day of the calendar month.',
  quarter_num       INT          COMMENT 'Calendar quarter, 1-4.',
  year_num          INT          COMMENT 'Calendar year.',
  season_code       STRING       COMMENT 'Fashion season: SS (Spring/Summer, March to August) or AW (Autumn/Winter, September to February).',
  season_year       INT          COMMENT 'Year in which the season starts. AW 2026 runs from September 2026 to February 2027.',
  season_label      STRING       COMMENT 'Season and year, e.g. AW26 or SS27. Use this to compare one season with another.',
  demand_index      DECIMAL(4,2) COMMENT 'Seasonal demand index for the month: 1.00 = an average month, 1.28 = 28% above average. From the merchandise planning season calendar.',
  as_of_date        DATE    COMMENT 'The latest data date: the date of the latest stock snapshot. Treat this as "today" for every business question. All relative periods (last 7 days, last 28 days, last 4 weeks, this month) count back from this date, not from the system clock.',
  days_before_as_of INT     COMMENT 'Days between this date and the as-of date: 0 = the as-of date, 1 = the day before, 27 = 27 days before. Negative = after the as-of date (no data yet).',
  is_last_7_days    BOOLEAN COMMENT 'True for the 7 days ending on the as-of date (inclusive). Use for "last week" / "last 7 days".',
  is_last_28_days   BOOLEAN COMMENT 'True for the 28 days ending on the as-of date (inclusive). Use for "last 4 weeks" / "last 28 days" / "recent". Same window as the 28-day sales in inventory_position.',
  is_complete_week  BOOLEAN COMMENT 'True when the whole Monday-to-Sunday week is on or before the as-of date. Filter on this when comparing weeks, to avoid a partial week.',
  is_complete_month BOOLEAN COMMENT 'True when the whole calendar month is on or before the as-of date. Filter on this when comparing months; the as-of month is usually partial and must be flagged as such.',
  is_last_complete_week  BOOLEAN COMMENT 'True for the 7 days of the latest COMPLETE Monday-to-Sunday week before the as-of date. Use this for "last week" and "previous week".',
  is_last_complete_month BOOLEAN COMMENT 'True for the days of the latest COMPLETE calendar month before the as-of date. Use this for "last month" and "previous month" - never all complete months.',
  CONSTRAINT dim_date_pk PRIMARY KEY (calendar_date)
)
COMMENT 'Calendar dimension: one row per day from 2024 to 2027, with week (Monday start), month, quarter, fashion season (SS = March-August, AW = September-February) and the seasonal demand index. Join any fact table on its date column to group by week, month or season. Relative periods (last 7/28 days, complete weeks and months) are anchored on as_of_date, the latest data date, not on the system clock.'
TBLPROPERTIES ('layer' = 'gold')
AS
WITH days AS (
  SELECT explode(sequence(DATE'2024-01-01', DATE'2027-12-31', INTERVAL 1 DAY)) AS d
),
as_of AS (
  SELECT as_of_date,
         add_months(CAST(date_trunc('MONTH', date_add(as_of_date, 1)) AS DATE), -1) AS last_complete_month_start,
         date_sub(CAST(date_trunc('WEEK',  date_add(as_of_date, 1)) AS DATE), 7)    AS last_complete_week_start
  FROM (SELECT MAX(snapshot_date) AS as_of_date FROM silver.stock_snapshot)
),
seasonal_index AS (
  SELECT month_num, demand_index
  FROM silver.season_calendar
  WHERE season = 'All season' AND climate_zone = 'plains'
)
SELECT
  days.d                                                   AS calendar_date,
  (dayofweek(days.d) + 5) % 7 + 1                          AS day_of_week_num,
  date_format(days.d, 'EEEE')                              AS day_name,
  dayofweek(days.d) IN (1, 7)                              AS is_weekend,
  CAST(date_trunc('WEEK', days.d) AS DATE)                 AS week_start_date,
  weekofyear(days.d)                                       AS iso_week_num,
  month(days.d)                                            AS month_num,
  date_format(days.d, 'MMMM')                              AS month_name,
  CAST(date_trunc('MONTH', days.d) AS DATE)                AS month_start_date,
  quarter(days.d)                                          AS quarter_num,
  year(days.d)                                             AS year_num,
  CASE WHEN month(days.d) BETWEEN 3 AND 8 THEN 'SS' ELSE 'AW' END             AS season_code,
  CASE WHEN month(days.d) <= 2 THEN year(days.d) - 1 ELSE year(days.d) END    AS season_year,
  concat(
    CASE WHEN month(days.d) BETWEEN 3 AND 8 THEN 'SS' ELSE 'AW' END,
    right(CAST(CASE WHEN month(days.d) <= 2 THEN year(days.d) - 1 ELSE year(days.d) END AS STRING), 2)
  )                                                        AS season_label,
  si.demand_index,
  a.as_of_date,
  datediff(a.as_of_date, days.d)                                         AS days_before_as_of,
  datediff(a.as_of_date, days.d) BETWEEN 0 AND 6                         AS is_last_7_days,
  datediff(a.as_of_date, days.d) BETWEEN 0 AND 27                        AS is_last_28_days,
  date_add(CAST(date_trunc('WEEK', days.d) AS DATE), 6) <= a.as_of_date  AS is_complete_week,
  last_day(days.d) <= a.as_of_date                                       AS is_complete_month,
  CAST(date_trunc('WEEK',  days.d) AS DATE) = a.last_complete_week_start   AS is_last_complete_week,
  CAST(date_trunc('MONTH', days.d) AS DATE) = a.last_complete_month_start  AS is_last_complete_month
FROM days
LEFT JOIN seasonal_index si ON si.month_num = month(days.d)
CROSS JOIN as_of a;

CREATE OR REFRESH MATERIALIZED VIEW gold.dim_location (
  location_id           STRING        NOT NULL COMMENT 'Location code: S01-S12 for stores, W01 for the distribution centre (DC). Primary key.',
  location_name         STRING        COMMENT 'Location name, e.g. Bangkok Siam Square or Chiang Mai.',
  location_type         STRING        COMMENT 'Store or DC (distribution centre). The DC holds stock for replenishing stores and does not sell to customers.',
  is_store              BOOLEAN       COMMENT 'True for the 12 stores, false for the DC. Use to exclude the DC from sales analysis.',
  town                  STRING        COMMENT 'Town or district of the location.',
  region                STRING        COMMENT 'Bangkok Metro (Bangkok and Nonthaburi, including the DC) or Regional (all other towns).',
  country               STRING        COMMENT 'Country of the location. All locations are in Thailand.',
  store_status          STRING        COMMENT 'Trading status of a store, e.g. open. Empty for the DC.',
  store_grade           STRING        COMMENT 'Store grade by size and sales level: A = largest (2,200 sq ft), B = medium (1,700 sq ft), C = smallest (1,200 sq ft). Empty for the DC.',
  planning_tier         INT           COMMENT 'Planning tier: 1 = highest priority when stock is scarce, 3 = lowest. Empty for the DC.',
  selling_area_sqft     INT           COMMENT 'Selling floor area in square feet. Empty for the DC.',
  route_id              STRING        COMMENT 'Delivery route (regional run) that serves the store, e.g. TH-R1. Stores on the same route can share a delivery run.',
  route_name            STRING        COMMENT 'Name of the delivery route, e.g. Regional run 1.',
  route_stop_order      INT           COMMENT 'Position of the store on its delivery route: 1 = first stop.',
  route_run_days        STRING        COMMENT 'Days the delivery route runs, e.g. Mon / Thu.',
  vehicle_cost_per_run_thb DECIMAL(10,2) COMMENT 'Cost of one delivery run on this route, in Thai baht (THB).',
  opened_on             DATE          COMMENT 'Date the store opened.',
  CONSTRAINT dim_location_pk PRIMARY KEY (location_id)
)
COMMENT 'Location dimension: one row per store (12) and for the distribution centre (1), with type, region, grade, planning tier, selling area and delivery route. Join facts on location_id.'
TBLPROPERTIES ('layer' = 'gold')
AS SELECT
  l.location_id,
  l.location_name,
  l.location_type,
  l.location_type = 'Store'                                           AS is_store,
  l.town,
  CASE WHEN l.location_type = 'DC' OR l.town LIKE 'Bangkok%' OR l.town = 'Nonthaburi'
       THEN 'Bangkok Metro' ELSE 'Regional' END                       AS region,
  l.country,
  l.store_status,
  l.grade                                                             AS store_grade,
  t.tier                                                              AS planning_tier,
  l.selling_area_sqft,
  r.route_id,
  r.route_name,
  r.stop_order                                                        AS route_stop_order,
  array_join(r.run_days, ' / ')                                       AS route_run_days,
  r.vehicle_cost_per_run                                              AS vehicle_cost_per_run_thb,
  l.opened_on
FROM silver.location l
LEFT JOIN silver.store_tier t USING (location_id)
LEFT JOIN silver.route      r USING (location_id);

CREATE OR REFRESH MATERIALIZED VIEW gold.dim_product (
  sku                      STRING        NOT NULL COMMENT 'Stock keeping unit: one style in one colour and one size, e.g. SST014-WH1-39. Primary key.',
  style_id                 STRING        COMMENT 'Style code, e.g. SST014. A style is one shoe design; it comes in several colours and sizes.',
  style_name               STRING        COMMENT 'Style name, e.g. Urban Running B. NOT unique: 72 styles share 48 names, because the same name is used for a men and a women style. To rank or count styles, group by style_id.',
  style_colour             STRING        COMMENT 'Style and colour together, e.g. SST014-White. Size curves and size availability are analysed at this level.',
  brand                    STRING        COMMENT 'Brand name. Siam Stride is a fictional brand.',
  gender                   STRING        COMMENT 'Target customer: Men, Women, Kids or Unisex.',
  category                 STRING        COMMENT 'Product category — the main way to group products: Running, Sneakers, Sandals, School shoes. Use this column whenever the user says "category", "product category", "product type", "type of shoe", "shoe type" or "department". Not the same as gender_category (e.g. "Women Running"), and not product_type (a replenishment flag).',
  gender_category          STRING        COMMENT 'Gender and category together, e.g. Men Running. The main way the business groups products.',
  colour                   STRING        COMMENT 'Colour: Black or White.',
  size                     INT           COMMENT 'Shoe size (EU). Adult sizes 36-45, kids sizes 28-35.',
  size_set                 STRING        COMMENT 'Size range the SKU belongs to: foot (adult) or kidsfoot (kids).',
  is_core_size             BOOLEAN       COMMENT 'True for the best-selling middle sizes of the range (adult 39-42, kids 30-33). Running out of core sizes loses the most sales.',
  assortment_type STRING COMMENT 'Assortment / replenishment type (Basic = always-stocked lines). NOT the product category. For "product type", "type of shoe" or "category" use the category column.',
  fabric                   STRING        COMMENT 'Main material, e.g. Mesh and rubber.',
  season                   STRING        COMMENT 'Season the product is designed for, e.g. All season.',
  mrp_thb                  DECIMAL(10,2) COMMENT 'Maximum retail price (full selling price) per pair, in Thai baht (THB), before discounts.',
  cost_price_thb           DECIMAL(10,2) COMMENT 'Purchase cost per pair from the supplier, in Thai baht (THB).',
  gross_margin_pct         DECIMAL(5,2)  COMMENT 'Gross margin at full price, in percent: (MRP - cost) / MRP x 100.',
  supplier_id              STRING        COMMENT 'Supplier code, e.g. THV1.',
  supplier_name            STRING        COMMENT 'Supplier name.',
  supplier_city            STRING        COMMENT 'City where the supplier is based.',
  supplier_lead_time_days  INT           COMMENT 'Days from placing a purchase order with the supplier until stock arrives at the DC.',
  launch_date              DATE          COMMENT 'Date the product was launched.',
  CONSTRAINT dim_product_pk PRIMARY KEY (sku)
)
COMMENT 'Product dimension: one row per SKU (style + colour + size) with category, gender, size and core-size flag, prices and margin in THB, and supplier with lead time. Join facts on sku.'
TBLPROPERTIES ('layer' = 'gold')
AS SELECT
  p.sku,
  p.style_id,
  p.style_name,
  concat(p.style_id, '-', p.colour)                                   AS style_colour,
  p.brand,
  p.gender,
  p.category,
  concat(p.gender, ' ', p.category)                                   AS gender_category,
  p.colour,
  p.size,
  p.size_set,
  array_contains(ss.core_sizes, p.size)                               AS is_core_size,
  p.product_type                                                      AS assortment_type,
  p.fabric,
  p.season,
  p.mrp                                                               AS mrp_thb,
  p.cost_price                                                        AS cost_price_thb,
  CAST(ROUND((p.mrp - p.cost_price) / p.mrp * 100, 2) AS DECIMAL(5,2)) AS gross_margin_pct,
  p.supplier_id,
  s.supplier_name,
  s.city                                                              AS supplier_city,
  s.lead_time_days                                                    AS supplier_lead_time_days,
  p.launch_date
FROM silver.product p
LEFT JOIN silver.size_set ss USING (size_set)
LEFT JOIN silver.supplier s  USING (supplier_id);
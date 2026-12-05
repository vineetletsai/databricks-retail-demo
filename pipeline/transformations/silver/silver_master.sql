-- =====================================================================
-- Silver · Master data
-- Pattern B: current state from the latest delivery, as a materialized view
-- =====================================================================

CREATE OR REFRESH MATERIALIZED VIEW silver.location (
  CONSTRAINT key_present         EXPECT (location_id IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT known_location_type EXPECT (location_type IN ('Store', 'DC'))
)
COMMENT 'Locations, as of the latest delivery: the 12 stores and the distribution centre (DC), with town, grade (A/B/C), status and selling area. location_type separates stores from the DC. Source: bronze.location.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'master_data')
AS SELECT
  store_id                                                  AS location_id,
  store_name                                                AS location_name,
  CASE WHEN status = 'warehouse' THEN 'DC' ELSE 'Store' END AS location_type,
  town,
  state                                                     AS country,
  CASE WHEN status = 'warehouse' THEN NULL ELSE status END  AS store_status,
  climate_zone,
    CASE WHEN status = 'warehouse' THEN NULL ELSE grade END   AS grade,
  CAST(try_cast(opened_on AS TIMESTAMP) AS DATE)            AS opened_on,
  try_cast(try_cast(fashion_area_sqft AS DOUBLE) AS INT)    AS selling_area_sqft,
  try_cast(delivery_date AS DATE)                           AS as_of_date
FROM bronze.location
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.location)
QUALIFY ROW_NUMBER() OVER (PARTITION BY store_id ORDER BY _ingested_at DESC) = 1;

CREATE OR REFRESH MATERIALIZED VIEW silver.product (
  CONSTRAINT sku_present      EXPECT (sku IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT valid_sku_format EXPECT (sku RLIKE '^SST[0-9]{3}-[A-Z]{2}[0-9]-[0-9]{2}$'),
  CONSTRAINT positive_price   EXPECT (mrp > 0 AND cost_price > 0),
  CONSTRAINT price_above_cost EXPECT (mrp >= cost_price)
)
COMMENT 'Product master, as of the latest delivery: one row per SKU (style + colour + size), with category, gender, prices in THB and supplier. Source: bronze.product.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'master_data')
AS SELECT
  sku,
  style_id,
  style_name,
  brand,
  gender,
  category,
  colour,
  try_cast(size AS INT)                               AS size,
  size_set,
  fabric,
  season,
  type                                                AS product_type,
  try_cast(mrp        AS DECIMAL(10,2))               AS mrp,
  try_cast(cost_price AS DECIMAL(10,2))               AS cost_price,
  supplier_id,
  CAST(try_cast(launch_date AS TIMESTAMP) AS DATE)    AS launch_date,
  try_cast(delivery_date AS DATE)                     AS as_of_date
FROM bronze.product
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.product)
QUALIFY ROW_NUMBER() OVER (PARTITION BY sku ORDER BY _ingested_at DESC) = 1;

CREATE OR REFRESH MATERIALIZED VIEW silver.supplier (
  CONSTRAINT key_present        EXPECT (supplier_id IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT positive_lead_time EXPECT (lead_time_days > 0)
)
COMMENT 'Suppliers, as of the latest delivery: city, lead time in days (from order to arrival at the DC) and payment terms in days. Source: bronze.supplier.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'master_data')
AS SELECT
  supplier_id,
  supplier_name,
  type                                    AS supplier_type,
  city,
  try_cast(lead_time_days     AS INT)     AS lead_time_days,
  try_cast(payment_terms_days AS INT)     AS payment_terms_days,
  try_cast(delivery_date AS DATE)         AS as_of_date
FROM bronze.supplier
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.supplier)
QUALIFY ROW_NUMBER() OVER (PARTITION BY supplier_id ORDER BY _ingested_at DESC) = 1;

CREATE OR REFRESH MATERIALIZED VIEW silver.size_set (
  CONSTRAINT key_present EXPECT (size_set IS NOT NULL) ON VIOLATION DROP ROW,
    CONSTRAINT sizes_parsed EXPECT (size(sizes) > 0 AND NOT exists(sizes, x -> x IS NULL) AND NOT exists(core_sizes, x -> x IS NULL))
)
COMMENT 'Size ranges, as of the latest delivery: all sizes and the core sizes (the best-selling middle of the range) for each size set, e.g. foot (adult) and kidsfoot. Source: bronze.size_set.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'master_data')
AS SELECT
  size_set,
  transform(split(sizes,      ' / '), x -> try_cast(x AS INT)) AS sizes,
  transform(split(core_sizes, ' / '), x -> try_cast(x AS INT)) AS core_sizes,
  try_cast(delivery_date AS DATE)                              AS as_of_date
FROM bronze.size_set
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.size_set)
QUALIFY ROW_NUMBER() OVER (PARTITION BY size_set ORDER BY _ingested_at DESC) = 1;


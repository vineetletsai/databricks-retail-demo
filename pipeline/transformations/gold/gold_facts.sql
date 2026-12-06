-- =====================================================================
-- Gold · Facts
-- Lean tables: keys + measures. Descriptive attributes come from dimensions.
-- =====================================================================

CREATE OR REFRESH MATERIALIZED VIEW gold.fct_sales_daily (
  sales_date        DATE          NOT NULL COMMENT 'Day of the sales. Joins to dim_date.calendar_date.',
  location_id       STRING        NOT NULL COMMENT 'Store where the sales happened. Joins to dim_location.location_id.',
  sku               STRING        NOT NULL COMMENT 'Product sold. Joins to dim_product.sku.',
  units_sold        INT           COMMENT 'Pairs sold to customers that day (before returns).',
  units_returned    INT           COMMENT 'Pairs returned by customers that day.',
  net_units         INT           COMMENT 'Pairs sold minus pairs returned. Use this as demand.',
  gross_sales_thb   DECIMAL(14,2) COMMENT 'Value of pairs sold at full price (MRP), in Thai baht (THB), before discounts and returns.',
  net_sales_thb     DECIMAL(14,2) COMMENT 'Revenue actually received after discounts, minus refunds for returns, in Thai baht (THB).',
  discount_thb      DECIMAL(14,2) COMMENT 'Total discount given on pairs sold: gross sales minus the amount paid, in Thai baht (THB).',
  bills             INT           COMMENT 'Number of distinct customer bills (transactions) containing this SKU that day.',
  CONSTRAINT fct_sales_daily_pk          PRIMARY KEY (sales_date, location_id, sku),
  CONSTRAINT fct_sales_daily_date_fk     FOREIGN KEY (sales_date)  REFERENCES gold.dim_date(calendar_date),
  CONSTRAINT fct_sales_daily_location_fk FOREIGN KEY (location_id) REFERENCES gold.dim_location(location_id),
  CONSTRAINT fct_sales_daily_product_fk  FOREIGN KEY (sku)         REFERENCES gold.dim_product(sku)
)
COMMENT 'Daily sales fact: one row per SKU per store per day that had sales or returns, with units and values in THB. The basis for demand history, forecasting and sell-through. Days without sales have no row (zero demand).'
TBLPROPERTIES ('layer' = 'gold')
AS SELECT
  bill_date                                                                   AS sales_date,
  store_id                                                                    AS location_id,
  sku,
  CAST(SUM(IF(line_type = 'Sale',   ABS(qty), 0)) AS INT)                     AS units_sold,
  CAST(SUM(IF(line_type = 'Return', ABS(qty), 0)) AS INT)                     AS units_returned,
  CAST(SUM(IF(line_type = 'Return', -ABS(qty), ABS(qty))) AS INT)             AS net_units,
  CAST(SUM(IF(line_type = 'Sale', ABS(qty) * mrp, 0)) AS DECIMAL(14,2))       AS gross_sales_thb,
  CAST(SUM(IF(line_type = 'Return', -ABS(net_amount), ABS(net_amount))) AS DECIMAL(14,2)) AS net_sales_thb,
  CAST(SUM(IF(line_type = 'Sale', ABS(qty) * mrp - ABS(net_amount), 0)) AS DECIMAL(14,2)) AS discount_thb,
  CAST(COUNT(DISTINCT bill_no) AS INT)                                        AS bills
FROM silver.sales_line
GROUP BY bill_date, store_id, sku;

CREATE OR REFRESH MATERIALIZED VIEW gold.fct_stock_snapshot (
  snapshot_date     DATE    NOT NULL COMMENT 'Date the stock was counted (Mondays). Joins to dim_date.calendar_date.',
  location_id       STRING  NOT NULL COMMENT 'Store or DC holding the stock. Joins to dim_location.location_id.',
  sku               STRING  NOT NULL COMMENT 'Product. Joins to dim_product.sku.',
  on_hand_qty       INT     COMMENT 'Pairs physically on hand at the location on the snapshot date, including damaged or reserved pairs.',
  is_out_of_stock   BOOLEAN COMMENT 'True when on-hand stock is zero.',
  is_in_range_plan  BOOLEAN COMMENT 'True when the location is planned to carry this SKU (range plan). Always true for the DC. Out of stock matters most for SKUs that are in the range plan.',
  CONSTRAINT fct_stock_snapshot_pk          PRIMARY KEY (snapshot_date, location_id, sku),
  CONSTRAINT fct_stock_snapshot_date_fk     FOREIGN KEY (snapshot_date) REFERENCES gold.dim_date(calendar_date),
  CONSTRAINT fct_stock_snapshot_location_fk FOREIGN KEY (location_id)   REFERENCES gold.dim_location(location_id),
  CONSTRAINT fct_stock_snapshot_product_fk  FOREIGN KEY (sku)           REFERENCES gold.dim_product(sku)
)
COMMENT 'Weekly stock fact: pairs on hand per SKU per location (stores and DC) on each Monday snapshot, with out-of-stock and range-plan flags. Use for stock trends and stockout history.'
TBLPROPERTIES ('layer' = 'gold')
AS SELECT
  s.snapshot_date,
  s.location_id,
  s.sku,
  s.qty_on_hand                                              AS on_hand_qty,
  s.qty_on_hand = 0                                          AS is_out_of_stock,
  l.location_type = 'DC' OR r.sku IS NOT NULL                AS is_in_range_plan
FROM silver.stock_snapshot s
JOIN      silver.location   l ON l.location_id = s.location_id
LEFT JOIN silver.range_plan r ON r.location_id = s.location_id AND r.sku = s.sku;

CREATE OR REFRESH MATERIALIZED VIEW gold.fct_inbound (
  source_type        STRING  NOT NULL COMMENT 'Where the incoming stock comes from: Purchase order (supplier to DC), DC dispatch (DC to store) or Store transfer (store to store).',
  source_ref         STRING  NOT NULL COMMENT 'Reference of the source document: purchase order number or transfer order key (e.g. W:S03, T:S02>S01).',
  sku                STRING  NOT NULL COMMENT 'Product arriving. Joins to dim_product.sku.',
  location_id        STRING  COMMENT 'Location receiving the stock. Joins to dim_location.location_id. Purchase orders arrive at the DC.',
  from_party         STRING  COMMENT 'Sender: supplier code for purchase orders, location code for transfers.',
  expected_date      DATE    COMMENT 'Date the stock is expected to arrive: expected arrival for purchase orders, due date for transfers.',
  open_qty           INT     COMMENT 'Pairs still to arrive: ordered or sent quantity minus quantity already received.',
  document_status    STRING  COMMENT 'Current status of the source document, e.g. Dispatched or received.',
  CONSTRAINT fct_inbound_pk          PRIMARY KEY (source_type, source_ref, sku),
  CONSTRAINT fct_inbound_location_fk FOREIGN KEY (location_id) REFERENCES gold.dim_location(location_id),
  CONSTRAINT fct_inbound_product_fk  FOREIGN KEY (sku)         REFERENCES gold.dim_product(sku)
)
COMMENT 'Incoming stock fact: open quantities still to arrive at a location, from supplier purchase orders (to the DC) and from transfers (DC to store, store to store). Only lines with open quantity above zero. Use to avoid sending stock that is already on its way.'
TBLPROPERTIES ('layer' = 'gold')
AS
SELECT
  'Purchase order'                                            AS source_type,
  po.order_no                                                 AS source_ref,
  po.sku,
  (SELECT MIN(location_id) FROM silver.location WHERE location_type = 'DC') AS location_id,
  po.supplier_id                                              AS from_party,
  po.expected_arrival_date                                    AS expected_date,
  po.qty_ordered - COALESCE(po.qty_received, 0)               AS open_qty,
  po.status                                                   AS document_status
FROM silver.purchase_order_line po
WHERE po.qty_ordered - COALESCE(po.qty_received, 0) > 0

UNION ALL

SELECT
  CASE t.transfer_type WHEN 'warehouse_dispatch' THEN 'DC dispatch' ELSE 'Store transfer' END AS source_type,
  t.order_key                                                 AS source_ref,
  t.sku,
  t.to_location_id                                            AS location_id,
  t.from_location_id                                          AS from_party,
  t.due_date                                                  AS expected_date,
  t.qty - COALESCE(t.received_qty, 0)                         AS open_qty,
  t.status                                                    AS document_status
FROM silver.transfer_line t
WHERE t.qty - COALESCE(t.received_qty, 0) > 0;
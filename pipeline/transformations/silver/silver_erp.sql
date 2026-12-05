-- =====================================================================
-- Silver · ERP / inventory
-- =====================================================================

-- Pattern A: events (one snapshot per date), so a streaming table
CREATE OR REFRESH STREAMING TABLE silver.stock_snapshot (
  CONSTRAINT valid_snapshot_date EXPECT (snapshot_date IS NOT NULL)                    ON VIOLATION DROP ROW,
  CONSTRAINT keys_present        EXPECT (location_id IS NOT NULL AND sku IS NOT NULL)  ON VIOLATION DROP ROW,
  CONSTRAINT non_negative_stock  EXPECT (qty_on_hand >= 0)
)
COMMENT 'Validated stock snapshots: units on hand per location (store or DC) and SKU at each snapshot date. Source: bronze.stock_snapshot.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'erp')
AS SELECT
  CAST(try_cast(snapshot_date AS TIMESTAMP) AS DATE) AS snapshot_date,
  location_id,
  sku,
  try_cast(qty_on_hand AS INT)                       AS qty_on_hand,
  try_cast(delivery_date AS DATE)                    AS delivery_date,
  _source_file,
  _ingested_at
FROM STREAM(bronze.stock_snapshot);

-- =====================================================================
-- Pattern B: current state from the latest ERP delivery
-- =====================================================================

CREATE OR REFRESH MATERIALIZED VIEW silver.stock_condition (
  CONSTRAINT keys_present EXPECT (location_id IS NOT NULL AND sku IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT non_negative EXPECT (damaged_qty >= 0 AND reserved_qty >= 0)
)
COMMENT 'Current stock condition per location and SKU, as of the latest ERP delivery: units damaged and units reserved. These units are on hand but not available to sell. Source: bronze.stock_condition.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'erp')
AS SELECT
  location_id,
  sku,
  try_cast(damaged  AS INT)       AS damaged_qty,
  try_cast(reserved AS INT)       AS reserved_qty,
  try_cast(delivery_date AS DATE) AS as_of_date
FROM bronze.stock_condition
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.stock_condition)
QUALIFY ROW_NUMBER() OVER (PARTITION BY location_id, sku ORDER BY _ingested_at DESC) = 1;

CREATE OR REFRESH MATERIALIZED VIEW silver.purchase_order_line (
  CONSTRAINT keys_present        EXPECT (order_no IS NOT NULL AND sku IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT positive_qty        EXPECT (qty_ordered > 0),
  CONSTRAINT received_within_ordered EXPECT (qty_received <= qty_ordered),
  CONSTRAINT arrival_after_order EXPECT (expected_arrival_date >= order_date)
)
COMMENT 'Current purchase order lines, as of the latest ERP delivery: SKU quantities ordered from suppliers, with order date, expected arrival at the DC, status and quantity received so far. Open quantity (ordered minus received) is stock on its way to the DC. Source: bronze.purchase_order_line.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'erp')
AS SELECT
  order_no,
  order_type,
  supplier_id,
  style_id,
  sku,
  CAST(try_cast(order_date       AS TIMESTAMP) AS DATE) AS order_date,
  CAST(try_cast(expected_arrival AS TIMESTAMP) AS DATE) AS expected_arrival_date,
  CAST(try_cast(actual_arrival   AS TIMESTAMP) AS DATE) AS actual_arrival_date,
  status,
  try_cast(try_cast(days_late AS DOUBLE) AS INT)        AS days_late,
  try_cast(qty_ordered  AS INT)                         AS qty_ordered,
  try_cast(qty_received AS INT)                         AS qty_received,
  try_cast(delivery_date AS DATE)                       AS as_of_date
FROM bronze.purchase_order_line
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.purchase_order_line)
QUALIFY ROW_NUMBER() OVER (PARTITION BY order_no, sku ORDER BY _ingested_at DESC) = 1;

CREATE OR REFRESH MATERIALIZED VIEW silver.transfer_line (
  CONSTRAINT keys_present        EXPECT (order_key IS NOT NULL AND sku IS NOT NULL) ON VIOLATION DROP ROW,
  CONSTRAINT known_transfer_type EXPECT (transfer_type IN ('store_transfer', 'warehouse_dispatch')),
  CONSTRAINT different_locations EXPECT (from_location_id <> to_location_id),
  CONSTRAINT positive_qty        EXPECT (qty > 0),
  CONSTRAINT received_within_qty EXPECT (received_qty <= qty)
)
COMMENT 'Current stock movement lines, as of the latest ERP delivery: SKU quantities moved from the DC to a store (warehouse_dispatch) or between two stores (store_transfer), with stock levels before the move, approval time, due date, and packed and received quantities. Source: bronze.transfer_line.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'erp')
AS SELECT
  order_key,
  sku,
  kind                                                   AS transfer_type,
  from_id                                                AS from_location_id,
  to_id                                                  AS to_location_id,
  try_cast(qty             AS INT)                       AS qty,
  try_cast(source_stock    AS INT)                       AS from_stock_before,
  try_cast(receiving_stock AS INT)                       AS to_stock_before,
  CAST(try_cast(baseline_date AS TIMESTAMP) AS DATE)     AS baseline_date,
  try_cast(approved_at AS TIMESTAMP)                     AS approved_at,
  CAST(try_cast(due_date AS TIMESTAMP) AS DATE)          AS due_date,
  try_cast(packed_qty    AS INT)                         AS packed_qty,
  try_cast(confirmed_qty AS INT)                         AS confirmed_qty,
  try_cast(received_qty  AS INT)                         AS received_qty,
  try_cast(received_at AS TIMESTAMP)                     AS received_at,
  status,
  try_cast(delivery_date AS DATE)                        AS as_of_date
FROM bronze.transfer_line
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.transfer_line)
QUALIFY ROW_NUMBER() OVER (PARTITION BY order_key, sku ORDER BY _ingested_at DESC) = 1;

CREATE OR REFRESH MATERIALIZED VIEW silver.transfer_doc (
  CONSTRAINT key_present EXPECT (order_key IS NOT NULL) ON VIOLATION DROP ROW
)
COMMENT 'Transfer documents as posted in the ERP, as of the latest delivery: one row per transfer order, with ERP document number, document state and total pieces. Joins to silver.transfer_line on order_key. Source: bronze.transfer_doc.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'erp')
AS SELECT
  order_key,
  kind                                AS erp_system,
  doc_number                          AS erp_doc_number,
  state                               AS doc_state,
  try_cast(pieces AS INT)             AS pieces,
  try_cast(created_at AS TIMESTAMP)   AS created_at,
  try_cast(posted_at  AS TIMESTAMP)   AS posted_at,
  try_cast(delivery_date AS DATE)     AS as_of_date
FROM bronze.transfer_doc
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.transfer_doc)
QUALIFY ROW_NUMBER() OVER (PARTITION BY order_key ORDER BY _ingested_at DESC) = 1;

CREATE OR REFRESH MATERIALIZED VIEW silver.purchase_doc (
  CONSTRAINT key_present EXPECT (erp_doc_number IS NOT NULL) ON VIOLATION DROP ROW
)
COMMENT 'Purchase documents created in the ERP from approved buy suggestions, as of the latest delivery: ERP document number, state and total pieces. Source: bronze.purchase_doc.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'erp')
AS SELECT
  try_cast(decision_id AS BIGINT)     AS decision_id,
  suggestion_key,
  kind                                AS erp_system,
  doc_number                          AS erp_doc_number,
  state                               AS doc_state,
  try_cast(pieces AS INT)             AS pieces,
  try_cast(created_at AS TIMESTAMP)   AS created_at,
  try_cast(delivery_date AS DATE)     AS as_of_date
FROM bronze.purchase_doc
WHERE delivery_date = (SELECT MAX(delivery_date) FROM bronze.purchase_doc)
QUALIFY ROW_NUMBER() OVER (PARTITION BY doc_number ORDER BY _ingested_at DESC) = 1;
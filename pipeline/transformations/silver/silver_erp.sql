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
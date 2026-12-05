-- =====================================================================
-- Silver · POS
-- Typed, validated sales lines. One row per item sold or returned.
-- =====================================================================

CREATE OR REFRESH STREAMING TABLE silver.sales_line (
  -- Unusable rows: dropped, and counted in the event log
  CONSTRAINT bill_no_present    EXPECT (bill_no IS NOT NULL)            ON VIOLATION DROP ROW,
  CONSTRAINT valid_bill_date    EXPECT (bill_date IS NOT NULL)          ON VIOLATION DROP ROW,
  CONSTRAINT valid_qty          EXPECT (qty IS NOT NULL AND qty <> 0)   ON VIOLATION DROP ROW,
  -- Suspicious rows: kept, and counted as warnings
  CONSTRAINT valid_sku_format   EXPECT (sku RLIKE '^SST[0-9]{3}-[A-Z]{2}[0-9]-[0-9]{2}$'),
  CONSTRAINT known_line_type    EXPECT (line_type IN ('Sale', 'Return')),
  CONSTRAINT net_within_mrp     EXPECT (ABS(net_amount) <= ABS(qty) * mrp)
)
COMMENT 'Validated POS sales lines: one row per item sold or returned at a store, with typed dates, quantities and amounts in THB. Source: bronze.sales_lines. Rows without a bill number, a valid date or a non-zero quantity are removed.'
TBLPROPERTIES ('layer' = 'silver', 'source_system' = 'pos')
AS SELECT
  try_cast(id AS BIGINT)                              AS source_line_id,
  bill_no,
  CAST(try_cast(bill_date AS TIMESTAMP) AS DATE)      AS bill_date,
  store_id,
  sku,
  line_type,
  try_cast(qty          AS INT)                       AS qty,
  try_cast(mrp          AS DECIMAL(10,2))             AS mrp,
  try_cast(discount_pct AS DECIMAL(5,2))              AS discount_pct,
  try_cast(net_amount   AS DECIMAL(12,2))             AS net_amount,
  original_bill_no,
  return_reason,
  try_cast(delivery_date AS DATE)                     AS delivery_date,
  _source_file,
  _ingested_at
FROM STREAM(bronze.sales_lines);
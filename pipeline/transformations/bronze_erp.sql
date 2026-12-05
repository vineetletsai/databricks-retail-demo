-- =====================================================================
-- Bronze · ERP / inventory system
-- Raw records exactly as delivered. Every column is a string; nothing is corrected.
-- =====================================================================

CREATE OR REFRESH STREAMING TABLE bronze.stock_snapshot
COMMENT 'Raw weekly stock snapshots from the ERP: quantity on hand per location (store or DC) and SKU on each snapshot date. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'erp')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/erp/stock_snapshot/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.stock_condition
COMMENT 'Raw stock condition records from the ERP: damaged and reserved units per location and SKU. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'erp')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/erp/stock_condition/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.purchase_order_line
COMMENT 'Raw purchase order lines from the ERP: SKU quantities ordered from suppliers, with order date, expected arrival and status. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'erp')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/erp/purchase_order_line/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.transfer_line
COMMENT 'Raw stock movement lines from the ERP: SKU quantities moved from the DC to a store (warehouse dispatch) or between stores (store transfer), with approval, packing and receipt details. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'erp')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/erp/transfer_line/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.transfer_doc
COMMENT 'Raw transfer documents as posted in the ERP: one row per transfer order, with ERP document number, state and total pieces. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'erp')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/erp/transfer_doc/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.purchase_doc
COMMENT 'Raw purchase documents as created in the ERP: one row per purchase order raised from an approved buy suggestion. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'erp')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/erp/purchase_doc/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;
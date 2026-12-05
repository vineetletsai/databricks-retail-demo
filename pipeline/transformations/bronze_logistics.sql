-- =====================================================================
-- Bronze · Logistics
-- =====================================================================

CREATE OR REFRESH STREAMING TABLE bronze.route
COMMENT 'Raw delivery routes: which regional run serves each store, run days, stop order and vehicle cost per run. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'logistics')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/logistics/route/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;
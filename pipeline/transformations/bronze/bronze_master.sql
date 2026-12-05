-- =====================================================================
-- Bronze · Master data (products, locations, suppliers)
-- =====================================================================

CREATE OR REFRESH STREAMING TABLE bronze.product
COMMENT 'Raw product master: one row per SKU (style + colour + size), with category, gender, prices and supplier. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'master_data')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/master/product/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.size_set
COMMENT 'Raw size sets: the list of sizes and core sizes for each size range (adult foot, kids foot). All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'master_data')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/master/size_set/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.location
COMMENT 'Raw location master: the 12 stores and the distribution centre (DC), with town, grade, status and selling area. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'master_data')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/master/location/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.supplier
COMMENT 'Raw supplier master: suppliers with city, lead time in days and payment terms. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'master_data')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/master/supplier/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;
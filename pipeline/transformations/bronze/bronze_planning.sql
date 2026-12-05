-- =====================================================================
-- Bronze · Merchandise planning (typically Excel/CSV uploads)
-- =====================================================================

CREATE OR REFRESH STREAMING TABLE bronze.range_plan
COMMENT 'Raw range plan: which SKUs each store is planned to carry, with launch, exit and first-received dates. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'planning')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/planning/range_plan/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.season_calendar
COMMENT 'Raw season calendar: monthly demand index (1.0 = average month) per season and climate zone. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'planning')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/planning/season_calendar/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.store_tier
COMMENT 'Raw store tiers: planning tier (1 = highest) assigned to each store. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'planning')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/planning/store_tier/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"') AS src;

CREATE OR REFRESH STREAMING TABLE bronze.planning_parameter
COMMENT 'Raw planning parameters and business rules: thresholds such as excess cover days, dead-stock days, forecast horizon and healthy stock ranges. Values may be numbers or JSON. All columns are strings, as delivered.'
TBLPROPERTIES ('layer' = 'bronze', 'source_system' = 'planning')
AS SELECT src.*, current_timestamp() AS _ingested_at, src._metadata.file_path AS _source_file
FROM STREAM read_files('${landing_root}/planning/parameters/',
  format => 'csv', header => true, inferColumnTypes => false, escape => '"', multiLine => true) AS src;
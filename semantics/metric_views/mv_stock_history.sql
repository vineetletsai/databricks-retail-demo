-- =====================================================================
-- Metric view: gold.mv_stock_history
-- Stock over time from the weekly stock snapshots: average stock levels
-- and how often SKUs were out of stock.
-- =====================================================================

CREATE OR REPLACE VIEW fashion_retail_inventory.gold.mv_stock_history
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
comment: "Stock over time, from the weekly stock counts taken every Monday at every store and the DC. Use it for questions about how stock levels and availability CHANGED or how OFTEN SKUs were out of stock (e.g. which sizes run out most often). For the stock position right now, use mv_inventory instead. Stock cannot be summed over time: use Average stock, never a sum across weeks."
source: fashion_retail_inventory.gold.fct_stock_snapshot

joins:
  - name: calendar
    source: fashion_retail_inventory.gold.dim_date
    "on": source.snapshot_date = calendar.calendar_date
  - name: location
    source: fashion_retail_inventory.gold.dim_location
    "on": source.location_id = location.location_id
  - name: product
    source: fashion_retail_inventory.gold.dim_product
    "on": source.sku = product.sku

dimensions:
  # --- time ---
  - name: snapshot_date
    expr: source.snapshot_date
    display_name: Stock count date
    comment: "Monday on which the stock was counted."
    synonyms: ["week", "snapshot date"]
  - name: month
    expr: calendar.month_start_date
    display_name: Month
  - name: season
    expr: calendar.season_label
    display_name: Season
  - name: is_last_28_days
    expr: calendar.is_last_28_days
    display_name: Last 28 days
    comment: "True for stock counts in the 28 days up to the latest data date (the last 4 weekly counts)."

  # --- location ---
  - name: location_name
    expr: location.location_name
    display_name: Location
    synonyms: ["store", "shop", "branch"]
  - name: is_store
    expr: location.is_store
    display_name: Is store
    comment: "True for stores, false for the DC."
  - name: region
    expr: location.region
    display_name: Region
  - name: store_grade
    expr: location.store_grade
    display_name: Store grade

  # --- product ---
  - name: style_name
    expr: product.style_name
    display_name: Style
    synonyms: ["model", "article"]
  - name: category
    expr: product.category
    display_name: Category
  - name: gender_category
    expr: product.gender_category
    display_name: Gender category
  - name: size
    expr: product.size
    display_name: Size
  - name: is_core_size
    expr: product.is_core_size
    display_name: Core size

measures:
  - name: stock_counts
    expr: COUNT(DISTINCT source.snapshot_date)
    display_name: Weekly stock counts
    comment: "Number of weekly stock counts in the period."
  - name: avg_stock_pairs
    expr: SUM(on_hand_qty) / NULLIF(COUNT(DISTINCT source.snapshot_date), 0)
    display_name: Average stock
    comment: "Average pairs on hand per weekly stock count over the period. Stock is not additive over time: this is the correct way to aggregate stock across weeks. For a single week it equals that week's stock."
    synonyms: ["average inventory", "stock level", "average stock level"]
    format:
      type: number
      decimal_places:
        type: max
        places: 0
  - name: ranged_sku_weeks
    expr: COUNT_IF(is_in_range_plan) FILTER (WHERE location.is_store)
    display_name: Ranged SKU-weeks (stores)
    comment: "Number of (SKU, store, week) combinations where the store was planned to carry the SKU. Stores only: availability is measured where customers buy."
  - name: stockout_sku_weeks
    expr: COUNT_IF(is_in_range_plan AND is_out_of_stock) FILTER (WHERE location.is_store)
    display_name: Stockout SKU-weeks (stores)
    comment: "Building block for Stockout frequency: the number of (SKU, store, week) combinations that were in the range plan but had zero pairs. Stores only. Do NOT use it on its own to compare sizes, stores or categories - their range sizes differ. To answer 'how often' or 'most often', use Stockout frequency."
  - name: stockout_frequency
    expr: MEASURE(stockout_sku_weeks) / NULLIF(MEASURE(ranged_sku_weeks), 0)
    display_name: Stockout frequency
    comment: "How often ranged SKUs were out of stock AT STORES: the share of weekly stock counts at which a SKU the store should carry had zero pairs. A rate, so sizes, stores and categories with different range sizes compare fairly. The answer to 'what runs out most often'. Based on pairs on hand (damaged or reserved pairs are not known historically). The DC is excluded."
    synonyms: ["how often out of stock", "historical stockout rate", "out-of-stock frequency", "runs out most often"]
    format:
      type: percentage
      decimal_places:
        type: max
        places: 1
  - name: in_stock_rate
    expr: 1 - MEASURE(stockout_frequency)
    display_name: In-stock rate
    comment: "Share of weekly stock counts at which ranged SKUs had stock: 1 minus stockout frequency."
    synonyms: ["availability", "on-shelf availability", "in-stock %"]
    format:
      type: percentage
      decimal_places:
        type: max
        places: 1
$$;
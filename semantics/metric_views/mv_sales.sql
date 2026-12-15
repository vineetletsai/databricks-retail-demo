-- =====================================================================
-- Metric view: gold.mv_sales
-- Official definitions of sales measures for Genie, dashboards and agents.
-- Run in the SQL editor on a SQL warehouse. Re-run after any change.
-- =====================================================================

CREATE OR REPLACE VIEW fashion_retail_inventory.gold.mv_sales
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
comment: "Store sales of Siam Stride (footwear, Thailand): sales value, pairs, discounts and returns by day, week, month, season, store and product. Amounts in Thai baht (THB). For recent periods use the dimensions is_last_7_days / is_last_28_days, which count back from the latest data date, not from today's date."
source: fashion_retail_inventory.gold.fct_sales_daily

joins:
  - name: calendar
    source: fashion_retail_inventory.gold.dim_date
    "on": source.sales_date = calendar.calendar_date
  - name: store
    source: fashion_retail_inventory.gold.dim_location
    "on": source.location_id = store.location_id
  - name: product
    source: fashion_retail_inventory.gold.dim_product
    "on": source.sku = product.sku

dimensions:
  # --- time ---
  - name: sales_date
    expr: sales_date
    display_name: Sales date
    comment: "Calendar day of the sale."
  - name: week_start
    expr: calendar.week_start_date
    display_name: Week
    comment: "Week of the sale, shown as its Monday. Weeks run Monday to Sunday."
  - name: month
    expr: calendar.month_start_date
    display_name: Month
    comment: "Month of the sale, shown as its first day."
  - name: year
    expr: calendar.year_num
    display_name: Year
  - name: season
    expr: calendar.season_label
    display_name: Season
    comment: "Fashion season, e.g. AW26 (Sep 2026 - Feb 2027) or SS26 (Mar - Aug 2026)."
  - name: is_last_7_days
    expr: calendar.is_last_7_days
    display_name: Last 7 days
    comment: "Rolling 7 days ending on the latest data date. Use only for 'last 7 days'. For 'last week' use Last complete week."
  - name: is_last_28_days
    expr: calendar.is_last_28_days
    display_name: Last 28 days
    comment: "Rolling 28 days ending on the latest data date. Use for 'last 4 weeks', 'last 28 days' or 'recent'. For 'last month' use Last complete month."
  - name: is_last_complete_week
    expr: calendar.is_last_complete_week
    display_name: Last complete week
    comment: "The latest complete Monday-to-Sunday week before the latest data date. Use this for 'last week'."
    synonyms: ["last week", "previous week"]
  - name: is_last_complete_month
    expr: calendar.is_last_complete_month
    display_name: Last complete month
    comment: "The latest complete calendar month before the latest data date. Use this for 'last month' - one month only, never all complete months."
    synonyms: ["last month", "previous month"]
  - name: is_complete_week
    expr: calendar.is_complete_week
    display_name: Complete week
    comment: "True when the whole week has data. Filter on it when comparing weeks."
  - name: is_complete_month
    expr: calendar.is_complete_month
    display_name: Complete month
    comment: "True when the whole month has data. The latest month is usually partial: filter on this when comparing months, or flag the partial month."

  # --- store ---
  - name: store_id
    expr: source.location_id
    display_name: Store ID
  - name: store_name
    expr: store.location_name
    display_name: Store
    synonyms: ["shop", "branch", "outlet"]
  - name: town
    expr: store.town
    display_name: Town
  - name: region
    expr: store.region
    display_name: Region
    comment: "Bangkok Metro (Bangkok and Nonthaburi) or Regional (all other towns)."
    synonyms: ["Bangkok vs regional", "metro vs upcountry"]
  - name: store_grade
    expr: store.store_grade
    display_name: Store grade
    comment: "Store grade A (largest, highest sales) to C (smallest)."

  # --- product ---
  - name: style_id
    expr: product.style_id
    display_name: Style ID
    comment: "Style code, e.g. SST014. Unique per style: use it to rank or count styles, because style names repeat across men and women styles."
  - name: style_name
    expr: product.style_name
    display_name: Style
    comment: "Style name, e.g. Urban Running B. NOT unique: 72 styles share 48 names, because the same name is used for a men and a women style. To rank or count styles, group by style_id (show style_name and gender_category next to it)."
    synonyms: ["model", "article", "product"]
  - name: category
    expr: product.category
    display_name: Category
    comment: "Product category: Running, Sneakers, Sandals or School shoes."
    synonyms: ["product type", "type of shoe", "shoe type"]
  - name: gender
    expr: product.gender
    display_name: Gender
  - name: gender_category
    expr: product.gender_category
    display_name: Gender category
    comment: "Gender and category combined, e.g. Men Running, Women Sneakers, Kids School shoes."
    synonyms: ["department"]
  - name: colour
    expr: product.colour
    display_name: Colour
    synonyms: ["color"]
  - name: size
    expr: product.size
    display_name: Size
  - name: is_core_size
    expr: product.is_core_size
    display_name: Core size
    comment: "True for the core (best-selling, middle) sizes of the size range."

measures:
  - name: net_sales
    expr: SUM(net_sales_thb)
    display_name: Net sales
    comment: "Sales value after discounts and minus returns, in THB. The default meaning of 'sales' or 'revenue'."
    synonyms: ["sales", "revenue", "turnover", "sales value", "net revenue"]
    format:
      type: currency
      currency_code: THB
  - name: gross_sales
    expr: SUM(gross_sales_thb)
    display_name: Gross sales
    comment: "Sales value at full price (MRP) before discounts, in THB."
    synonyms: ["sales at full price", "MRP value"]
    format:
      type: currency
      currency_code: THB
  - name: discount_value
    expr: SUM(discount_thb)
    display_name: Discount value
    comment: "Value of discounts given, in THB."
    synonyms: ["markdown value", "discounts"]
    format:
      type: currency
      currency_code: THB
  - name: discount_rate
    expr: MEASURE(discount_value) / NULLIF(MEASURE(gross_sales), 0)
    display_name: Discount rate
    comment: "Discount value as a share of gross sales."
    synonyms: ["average discount", "markdown rate", "discount %"]
    format:
      type: percentage
  - name: units_sold
    expr: SUM(units_sold)
    display_name: Pairs sold
    comment: "Pairs sold, NOT reduced by returns. The default meaning of 'units sold', 'pairs sold' or 'quantity sold'. For sales minus returns use Net pairs."
    synonyms: ["units sold", "quantity sold", "volume", "sold qty"]
  - name: units_returned
    expr: SUM(units_returned)
    display_name: Pairs returned
    comment: "Pairs returned by customers."
    synonyms: ["returns", "units returned"]
  - name: net_units
    expr: SUM(net_units)
    display_name: Net pairs
    comment: "Pairs sold minus pairs returned."
    synonyms: ["net units", "net quantity"]
  - name: return_rate
    expr: MEASURE(units_returned) / NULLIF(MEASURE(units_sold), 0)
    display_name: Return rate
    comment: "Pairs returned as a share of pairs sold."
    format:
      type: percentage
  - name: avg_selling_price
    expr: MEASURE(net_sales) / NULLIF(MEASURE(net_units), 0)
    display_name: Average selling price
    comment: "Net sales per net pair sold, in THB."
    synonyms: ["ASP", "average price"]
    format:
      type: currency
      currency_code: THB
$$;
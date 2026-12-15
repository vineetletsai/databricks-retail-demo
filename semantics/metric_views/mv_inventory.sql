-- =====================================================================
-- Metric view: gold.mv_inventory
-- Official definitions of the current stock position: availability,
-- cover, stock health, need and surplus. Basis for rebalancing.
-- =====================================================================

CREATE OR REPLACE VIEW fashion_retail_inventory.gold.mv_inventory
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
comment: "Current stock position of every SKU at every store and at the distribution centre (DC), as of the latest stock snapshot (the latest data date). Shows available stock, recent sales, days of cover, stock health (stockout, low, excess, dead), the pairs each store needs and the pairs it could give away. Use it for stock health, replenishment and stock-transfer (rebalancing) questions. Values are at purchase cost in Thai baht (THB). Sales-based measures use store rows only, so the DC never double-counts demand."
source: fashion_retail_inventory.gold.inventory_position

joins:
  - name: location
    source: fashion_retail_inventory.gold.dim_location
    "on": source.location_id = location.location_id
  - name: product
    source: fashion_retail_inventory.gold.dim_product
    "on": source.sku = product.sku

dimensions:
  # --- position ---
  - name: as_of_date
    expr: source.as_of_date
    display_name: As-of date
    comment: "Date of the stock position: the latest data date."
  - name: stock_status
    expr: source.stock_status
    display_name: Stock status
    comment: "Stock health of a SKU at a location. Stockout = nothing available; Low = below minimum cover (stores 30 days, DC 15); Healthy = within target cover (stores 30-50 days); Above target = above maximum but below 110 days; Excess = 110+ days of cover; Dead = no sale in 60+ days; Off-range = stock of a SKU the store is not planned to carry; Not carried = not in the store's range and no stock. Excess is a status, not an amount of money: for money tied up in excess stock use the measure excess_stock_value (only the pairs above maximum cover, plus Dead and Off-range stock), never the full stock value of Excess SKUs."
    synonyms: ["stock health", "inventory status"]
  - name: is_in_range_plan
    expr: source.is_in_range_plan
    display_name: In range plan
    comment: "True when the location is planned to carry the SKU. Always true for the DC."
    synonyms: ["carried", "ranged"]

  # --- location ---
  - name: location_id
    expr: source.location_id
    display_name: Location ID
  - name: location_name
    expr: location.location_name
    display_name: Location
    comment: "Store or distribution centre name."
    synonyms: ["store", "shop", "branch", "site"]
  - name: location_type
    expr: location.location_type
    display_name: Location type
    comment: "Store or DC (the distribution centre / warehouse that supplies the stores)."
    synonyms: ["warehouse or store"]
  - name: is_store
    expr: location.is_store
    display_name: Is store
    comment: "True for stores, false for the DC. Filter on it for store-only questions."
  - name: region
    expr: location.region
    display_name: Region
    comment: "Bangkok Metro (Bangkok, Nonthaburi and the DC) or Regional."
  - name: town
    expr: location.town
    display_name: Town
  - name: store_grade
    expr: location.store_grade
    display_name: Store grade
    comment: "Store grade A (largest) to C (smallest). Empty for the DC."
  - name: route_name
    expr: location.route_name
    display_name: Delivery route
    comment: "DC delivery route that serves the store. Stores on the same route are cheapest to move stock between."

  # --- product ---
  - name: sku
    expr: source.sku
    display_name: SKU
  - name: style_name
    expr: product.style_name
    display_name: Style
    comment: "Style name, e.g. Urban Running B. NOT unique: 72 styles share 48 names, because the same name is used for a men and a women style. To rank or count styles, group by style_name together with gender_category; that pair identifies one style."
    synonyms: ["model", "article", "product"]
  - name: category
    expr: product.category
    display_name: Category
    comment: "Running, Sneakers, Sandals or School shoes."
    synonyms: ["product type", "type of shoe", "shoe type"]
  - name: gender_category
    expr: product.gender_category
    display_name: Gender category
    comment: "Gender and category combined, e.g. Men Running."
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
    comment: "True for the core (best-selling, middle) sizes."

measures:
  # --- stock ---
  - name: available_pairs
    expr: SUM(available_qty)
    display_name: Available pairs
    comment: "Pairs available to sell or move: on hand minus damaged minus reserved. The default meaning of 'stock' or 'inventory'."
    synonyms: ["stock", "inventory", "stock on hand", "available stock"]
  - name: store_available_pairs
    expr: SUM(available_qty) FILTER (WHERE location.is_store)
    display_name: Store available pairs
    comment: "Available pairs at stores only (DC excluded)."
  - name: on_hand_pairs
    expr: SUM(on_hand_qty)
    display_name: On-hand pairs
    comment: "Pairs physically on hand, including damaged and reserved pairs."
  - name: inbound_pairs
    expr: SUM(inbound_qty)
    display_name: Inbound pairs
    comment: "Pairs on their way (open purchase orders to the DC and open transfers to stores)."
    synonyms: ["on order", "in transit", "incoming stock"]
  - name: stock_value
    expr: SUM(available_value_cost_thb)
    display_name: Stock value
    comment: "Value of available stock at purchase cost, in THB."
    synonyms: ["inventory value", "stock value at cost"]
    format:
      type: currency
      currency_code: THB

  # --- demand and cover ---
  - name: store_sales_28d
    expr: SUM(units_sold_28d) FILTER (WHERE location.is_store)
    display_name: Pairs sold (last 28 days)
    comment: "Net pairs sold by stores in the 28 days up to the latest data date. DC rows are excluded so chain demand is not counted twice."
    synonyms: ["recent sales", "sales last 4 weeks"]
  - name: avg_daily_sales
    expr: MEASURE(store_sales_28d) / 28.0
    display_name: Average daily sales
    comment: "Average pairs sold per day by stores over the last 28 days."
    synonyms: ["sales rate", "rate of sale", "daily run rate"]
  - name: days_of_cover
    expr: MEASURE(store_available_pairs) / NULLIF(MEASURE(avg_daily_sales), 0)
    display_name: Days of cover
    comment: "How many days the stores' available stock lasts at the recent sales rate: store available pairs / average daily store sales, calculated at the level you group by (not an average of SKU covers). Store targets: 30-50 days; 110+ days is excess. Empty when there were no sales."
    synonyms: ["cover", "weeks of cover", "stock cover", "coverage"]
    format:
      type: number
      decimal_places:
        type: max
        places: 0
  - name: dc_days_of_cover
    expr: SUM(available_qty) FILTER (WHERE NOT location.is_store) / NULLIF(SUM(units_sold_28d) FILTER (WHERE NOT location.is_store) / 28.0, 0)
    display_name: DC days of cover
    comment: "How many days the DC's available stock would supply all stores at the recent chain sales rate. DC targets: 15-30 days."
    synonyms: ["warehouse cover"]
  - name: sell_through_28d
    expr: MEASURE(store_sales_28d) / NULLIF(MEASURE(store_sales_28d) + MEASURE(store_available_pairs), 0)
    display_name: Sell-through (28 days)
    comment: "Share of the stores' stock that sold in the last 28 days: store pairs sold in the last 28 days / (those pairs + store pairs still available). Siam Stride's official short-term sell-through definition. It is not season-to-date sell-through (sold / received since launch)."
    synonyms: ["sell-through", "sell through rate", "sell-thru", "STR"]
    format:
      type: percentage
      decimal_places:
        type: max
        places: 1

  # --- stock health ---
  - name: ranged_skus
    expr: COUNT_IF(is_in_range_plan)
    display_name: Ranged SKUs
    comment: "Number of SKU-location combinations the location is planned to carry."
  - name: stockouts
    expr: COUNT_IF(stock_status = 'Stockout')
    display_name: Stockouts
    synonyms: ["stockouts", "most stockouts", "out of stock now", "currently out of stock", "stocked out SKUs"]
    comment: "Current stockouts: in-range SKUs with zero available stock at the latest data date. Default meaning of 'stockouts' unless the user asks how often or over time."
  - name: stockout_rate
    expr: MEASURE(stockouts) / NULLIF(MEASURE(ranged_skus), 0)
    display_name: Stockout rate
    comment: "Share of ranged SKU-location combinations that are out of stock right now. Use this rather than raw counts to compare stores, sizes or categories fairly."
    synonyms: ["OOS rate", "out-of-stock rate"]
    format:
      type: percentage
      decimal_places:
        type: max
        places: 1
  - name: low_stock_skus
    expr: COUNT_IF(stock_status = 'Low')
    display_name: Low-stock SKUs
    comment: "Number of SKU-location combinations below minimum cover."

  # --- rebalancing ---
  - name: need_pairs
    expr: SUM(need_qty)
    display_name: Pairs needed
    comment: "Pairs stores need to bring Stockout and Low SKUs up to maximum target cover, after counting stock already inbound."
    synonyms: ["shortfall", "replenishment need", "demand gap"]
  - name: store_surplus_pairs
    expr: SUM(surplus_qty) FILTER (WHERE location.is_store)
    display_name: Store surplus pairs
    comment: "Pairs at stores above maximum target cover, plus all pairs of Dead and Off-range SKUs. Stock that could be moved to stores that need it."
    synonyms: ["excess pairs", "overstock", "spare stock"]
  - name: excess_stock_value
    expr: SUM(surplus_value_cost_thb) FILTER (WHERE location.is_store)
    display_name: Excess stock value
    comment: "Money tied up in store stock that is not needed: the value at cost of the store surplus pairs (above maximum target cover, plus all Dead and Off-range stock). The official answer to 'how much money is tied up in excess stock'. DC stock is excluded: holding stock is the DC's job."
    synonyms: ["money tied up", "overstock value", "excess inventory value", "surplus value", "capital tied up"]
    format:
      type: currency
      currency_code: THB
  - name: dead_stock_value
    expr: SUM(available_value_cost_thb) FILTER (WHERE stock_status = 'Dead')
    display_name: Dead stock value
    comment: "Value at cost of stock with no sale in 60+ days."
    synonyms: ["non-moving stock value", "dead inventory"]
    format:
      type: currency
      currency_code: THB
  - name: dc_dispatchable_pairs
    expr: SUM(surplus_qty) FILTER (WHERE NOT location.is_store)
    display_name: DC pairs available to dispatch
    comment: "Pairs at the DC above its minimum buffer (15 days of chain demand): the first source for filling store needs, before moving stock between stores."
    synonyms: ["DC surplus", "warehouse stock available"]
$$;
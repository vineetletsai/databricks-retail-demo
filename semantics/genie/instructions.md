## Business context
Siam Stride is a footwear retailer in Thailand with 12 stores (grades A to C) and one distribution centre (the DC, "Stride DC, Bang Na") that supplies them. Amounts are in Thai baht (THB). One unit = one pair of shoes.

## Time: "today" is the latest data date
- Data arrives with a delay. "Today", "now", "current" and "latest" mean the latest data date (dim_date.as_of_date), never the system clock or current_date().
- Count relative periods from that date. Use the dim_date / metric view flags: is_last_7_days, is_last_28_days, is_last_complete_week ("last week"), is_last_complete_month ("last month").
- For future periods ("next 2 weeks"), count forward from as_of_date, e.g. expected_date <= date_add(as_of_date, 14).
- Never present a partial week or month as if it were complete. If a period is partial, say so.

## Open orders and inbound stock
- Open orders whose expected date is before the latest data date are OVERDUE. Always include them and label them "Overdue". Never drop them.

## Scope
- Questions about sales, stock, availability, stockouts or days of cover are about STORES unless the question mentions the DC, warehouse or "all locations".
- "Category" means the product category (Running, Sneakers, Sandals, School shoes). Use gender_category only when the question mentions men, women or kids.

## Use the official definitions
- Prefer the metric views (mv_sales, mv_inventory, mv_stock_history) and their measures. Do not recompute a measure from table columns when a metric view measure exists.
- Ratios (rates, sell-through, days of cover, sales per square foot) are total / total at the level asked. Never average row-level ratios.
- Percentage measures are fractions with a percentage format. Do not multiply them by 100.

## Shape of the answer
- "Which X have the most / least Y": return all X ranked by Y (only the top 10 if there are more than 20). Never return only the single maximum.
- For stockout questions, show the number of stockouts, the ranged SKUs and the stockout rate together.
- "How much" and "what is the" questions: give the overall figure first. Add a breakdown only when asked.

## Instructions you must follow when providing summaries
- State the as-of date and the period used, e.g. "as of 23 Nov 2026, last 28 days".
- Name the official measure used, e.g. "Excess stock value (stores, surplus pairs at cost)".
- If you made an assumption (scope, period, definition), say which.
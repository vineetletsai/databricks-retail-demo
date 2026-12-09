---
name: Days of cover
domain: SiamStrideRetail/StoreOperations
synonyms: [cover, stock cover, weeks of cover, coverage]
description: 'How many days the available stock lasts at the recent sales rate.'
related_assets: [fashion_retail_inventory.gold.mv_inventory, SiamStrideRetail/Merchandising.Product category]
certification: certified
---

## Definition
Days of cover = available pairs / average daily sales over the last 28 days.

Available pairs = on hand minus damaged minus reserved.

## Business use
- Store target: 30-50 days. Below 30 is Low, 110 or more is Excess.
- For a group (a category, a store, a region) cover is TOTAL available / TOTAL daily sales of the group - never the average of individual SKU covers.
- The DC's cover is measured against the sales of all stores it supplies (DC target 15-30 days).
- No sales in the last 28 days means cover cannot be calculated.

Official measures: Days of cover and DC days of cover in @fashion_retail_inventory.gold.mv_inventory.
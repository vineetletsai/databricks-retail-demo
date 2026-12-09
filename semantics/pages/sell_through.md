---
name: Sell-through
domain: SiamStrideRetail/Merchandising
synonyms: [sell-through rate, sell through, STR, sell-thru]
description: 'The share of the stores'' stock that sold in the last 28 days.'
related_assets: [fashion_retail_inventory.gold.mv_inventory, SiamStrideRetail/Merchandising.Product category]
certification: certified
---

## Definition
Sell-through (28 days) = pairs sold by stores in the last 28 days / (those pairs + pairs still available at stores).

This is Siam Stride's official short-term sell-through. It is not season-to-date sell-through (sold / received since launch), which is not yet available.

## Business use
- Higher is better: stock is turning into sales.
- Sell-through and days of cover move in opposite directions: sell-through = 1 / (1 + cover / 28).
- Compare by product category (Running, Sneakers, Sandals, School shoes) unless gender is asked for.
- When broken down by category, use the product category (see @Product category"), not gender category

Official measure: Sell-through (28 days) in @fashion_retail_inventory.gold.mv_inventory.
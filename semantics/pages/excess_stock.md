---
name: Excess stock
domain: SiamStrideRetail/StoreOperations
synonyms: [overstock, surplus stock, money tied up, capital tied up, dead stock, excess inventory]
description: 'Store stock beyond what is needed, and the money tied up in it.'
related_assets: [fashion_retail_inventory.gold.mv_inventory, SiamStrideRetail/Merchandising.Product category]
certification: certified
---

## Definition
Excess stock is store stock above what the store needs: pairs above the maximum target cover (50 days), plus ALL stock of Dead (no sale in 60+ days) and Off-range SKUs.

The money tied up in excess stock = the value of those surplus pairs at purchase cost.

## Business use
- "How much money is tied up in excess stock" is answered by Excess stock value in @fashion_retail_inventory.gold.mv_inventory. It covers stores only.
- DC stock is not excess: holding stock is the DC's job. DC stock above its minimum buffer is "available to dispatch".
- Do not confuse with the stock status "Excess" (110+ days of cover), which is only one of the sources of excess stock.
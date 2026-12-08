---
name: Stock rebalancing policy
domain: SiamStrideRetail/SupplyChain
synonyms: [stock transfer, rebalancing, redistribution, inter-store transfer, replenishment, where to get stock from, send stock to, get stock from, transfer stock]
description: 'The order in which Siam Stride fills store needs: DC first, then nearby stores, never over-allocating.'
related_assets: [fashion_retail_inventory.gold.inventory_position, fashion_retail_inventory.gold.dim_location, SiamStrideRetail/StoreOperations.Stock status, SiamStrideRetail.Latest data date]
certification: certified
---

## Definition
Rebalancing moves stock from where it is not needed to where it sells, before buying more.

## Policy
1. A store NEEDS stock for SKUs in status Stockout or Low: the pairs needed to reach maximum target cover, after counting inbound stock.
2. Supply comes first from the DC: its stock above the minimum buffer (15 days of chain demand).
3. Then from stores on the same delivery route (cheapest to move).
4. Then from other stores with the most surplus.
5. Never allocate more than the need in total across all sources.
6. Need that no source can fill is a candidate for a new purchase order.

## Business use
Answer "which stores should send stock to X" or "where should X get stock from" by applying this policy SKU by SKU, using need and surplus quantities from @fashion_retail_inventory.gold.inventory_position. Delivery routes are in @fashion_retail_inventory.gold.dim_location.
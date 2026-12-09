---
name: Stock status
domain: SiamStrideRetail/StoreOperations
synonyms: [stock health, inventory status, stock position]
description: 'The health of a product''s stock at a location: Stockout, Low, Healthy, Above target, Excess, Dead, Off-range.'
related_assets: [fashion_retail_inventory.gold.inventory_position, fashion_retail_inventory.gold.mv_inventory, SiamStrideRetail/Merchandising.Product category]
certification: certified
---

## Definition
Every SKU at every location gets one stock status, based on available stock and the recent sales rate (see Days of cover). Checked in this order:

| Status | Rule |
|---|---|
| Off-range | Stock of a SKU the store is not planned to carry |
| Not carried | Not in the store's range and no stock |
| Stockout | In range, nothing available |
| Dead | No sale in 60 days or more |
| Excess | 110 days of cover or more |
| Low | Below minimum cover: stores 30 days, DC 15 days |
| Healthy | Within target cover: stores 30-50 days, DC 15-30 days |
| Above target | Above maximum but below 110 days |

Thresholds come from Siam Stride's planning parameters and may change.

## Business use
- Stockout and Low SKUs need stock (see Stock rebalancing policy).
- Excess, Above target, Dead and Off-range stock is surplus that can be moved.
- Compare stores with the stockout RATE, not raw counts: stores carry different numbers of SKUs.

Current statuses: @fashion_retail_inventory.gold.inventory_position, measures in @fashion_retail_inventory.gold.mv_inventory.
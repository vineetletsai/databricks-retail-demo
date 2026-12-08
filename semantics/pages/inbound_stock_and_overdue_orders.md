---
name: Inbound stock and overdue orders
domain: SiamStrideRetail/SupplyChain
synonyms: [on order, incoming stock, deliveries, expected arrivals, in transit, open orders, arriving, due at the DC, expected deliveries]
description: 'Stock on its way to the DC or to stores, and when an order counts as overdue.'
related_assets: [fashion_retail_inventory.gold.fct_inbound, SiamStrideRetail.Latest data date]
certification: certified
---

## Definition
Inbound stock is the open quantity of purchase orders to the DC and of transfers to stores that has not yet been received.

An open order is OVERDUE when its expected date is before the latest data date and it is still open.

## Business use
- "Arriving in the next N weeks" counts forward from the latest data date.
- Always show overdue orders separately - never drop them. They are the orders a supply-chain manager must chase.
- Inbound stock is already counted when calculating what a store needs (need quantities are net of inbound).

Data: @fashion_retail_inventory.gold.fct_inbound.
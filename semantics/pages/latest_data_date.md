---
name: Latest data date
domain: SiamStrideRetail
synonyms: [today, now, current, as-of date, latest date, data date, last month, previous month, last week, last 4 weeks, last 28 days, next 2 weeks, recent, this month, year to date]
description: '"Today" in Siam Stride data means the latest data date, not the calendar date.'
related_assets: [fashion_retail_inventory.gold.dim_date]
certification: certified
---

## Definition
The latest data date (as-of date) is the date of the most recent stock count. Data arrives with a delay, so for every business question "today", "now", "current" and "latest" mean this date - never the calendar date.

The as-of date is available as as_of_date in @fashion_retail_inventory.gold.dim_date.

## Business use
- Relative periods count back from the as-of date: "last 7 days", "last 28 days / last 4 weeks", "last week" (latest complete Monday-Sunday week) and "last month" (latest complete calendar month).
- Future periods ("next 2 weeks") count forward from the as-of date.
- The month and week of the as-of date are usually partial. Never compare a partial period with complete ones without saying so.

## Examples
- As-of date 23 Nov 2026: "last month" = October 2026; "last 4 weeks" = 27 Oct - 23 Nov; "next 2 weeks" = up to 7 Dec.
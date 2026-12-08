-- =====================================================================
-- Certification of trusted gold assets (system.certification_status).
-- Re-run after re-creating objects in a new workspace.
-- =====================================================================

-- Metric views: the official definitions
SET TAG ON TABLE fashion_retail_inventory.gold.mv_sales         `system.certification_status` = `certified`;
SET TAG ON TABLE fashion_retail_inventory.gold.mv_inventory     `system.certification_status` = `certified`;
SET TAG ON TABLE fashion_retail_inventory.gold.mv_stock_history `system.certification_status` = `certified`;

-- Gold tables
SET TAG ON TABLE fashion_retail_inventory.gold.dim_date           `system.certification_status` = `certified`;
SET TAG ON TABLE fashion_retail_inventory.gold.dim_location       `system.certification_status` = `certified`;
SET TAG ON TABLE fashion_retail_inventory.gold.dim_product        `system.certification_status` = `certified`;
SET TAG ON TABLE fashion_retail_inventory.gold.fct_sales_daily    `system.certification_status` = `certified`;
SET TAG ON TABLE fashion_retail_inventory.gold.fct_stock_snapshot `system.certification_status` = `certified`;
SET TAG ON TABLE fashion_retail_inventory.gold.fct_inbound        `system.certification_status` = `certified`;
SET TAG ON TABLE fashion_retail_inventory.gold.inventory_position `system.certification_status` = `certified`;
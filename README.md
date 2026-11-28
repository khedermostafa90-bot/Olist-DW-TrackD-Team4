# Olist E-Commerce Data Warehouse Project — Track D (Shopping Baskets)

## Project Overview
An end-to-end **SQL Server Data Warehouse** built on the Olist E-Commerce dataset for **Team 4 (Track D: Shopping Baskets)**. The solution implements modular schemas (`src`, `stg`, `dw`, `sf`, `etl`), Star and Snowflake models, incremental batch loading (`B1`–`B3` + idempotent replay), Slowly Changing Dimensions (`SCD Type 0, 1, 2`), OLAP operations, and basket-level analytical extensions.

## Repository Contents
* `01_setup_and_src.sql` — Database initialization, schemas, source staging (`src`), and ETL audit/control tables (`etl.LoadLog`, `etl.BatchWatermark`, `etl.RejectedRecords`).
* `02_dw_snowflake_tables.sql` — Star Schema (`dw.FactSales` + 5 Dimensions), Snowflake Schema (`sf.DimProduct`, `sf.DimCategory`, `sf.vwFactSalesSnowflake`), and Track D tables (`dw.FactOrderBasket`, `dw.BridgeOrderProduct`).
* `03_etl_procedures.sql` & `03b_process_batch.sql` — Staging and incremental ETL procedures handling cleaning, unknown-member fallbacks, and SCD Type 0/1/2 logic.
* `04_run_batches_and_verify.sql` — Execution of `B1`, `B2`, `B3`, and `Replay B3` with mandatory verification checks (`LAB` test isolation via `IsTestData`).
* `05_olap_and_queries.sql` — OLAP queries (`ROLLUP`, `SLICE`, `DICE`, `PIVOT`) filtered on real business records (`IsTestData = 0`).
* `05b_track_d_and_x1.sql` — Track D basket distribution, product co-occurrence queries, and mandatory update test `X1`.
* `TrackD_DW_Report_Team4.pdf` — Complete executive report with schema diagrams, ETL/SCD verification screenshots, and business insights.
*# Olist-DW-TrackD-Team4

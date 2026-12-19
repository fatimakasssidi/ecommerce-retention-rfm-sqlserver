# Serving Contract (E11-01, E11-05)

Project: E-commerce Customer Retention & RFM (SQL Server)
Schema: `serving` in `ecommerce_rfm_dwh`. This is the only schema the Power BI reader (`powerbi_reader`) can query.
Status: **approved (E11-01 signed off). Views built from this contract.**

## Principles

1. Power BI reads `serving` only. It never reads `gold`, `silver` or `audit` directly.
2. Each view has one grain (one row = one thing), stated below.
3. Columns have business names (no `_key` surrogate keys, except where needed to join views).
4. Views read live data. The only table that is refreshed is the daily aggregate (E11-03), by a procedure.

## Views

| View | Grain (one row = one) | Columns | Source |
|---|---|---|---|
| `serving.v_orders` | an order (a session with a purchase) | order_date, customer_id, line_count, order_value | gold.fact_order, gold.dim_date, gold.dim_customer |
| `serving.v_order_lines` | a purchase line | order_date, product_id, customer_id, price | gold.fact_order_line, gold.dim_date, gold.dim_product, gold.dim_customer |
| `serving.v_products` | a product (one row per product in the catalogue) | product_id, category_group, brand_name | gold.dim_product, gold.dim_category, gold.dim_brand |
| `serving.v_customers` | a customer (one row, with RFM and churn at the latest snapshot) | customer_id, rfm_segment, recency_days, frequency, monetary, recency_score, frequency_score, monetary_score, churn_status, days_since_last_order, is_at_risk, orders, revenue, first_order_date, last_order_date | gold.v_customer_value, gold.report_customer_rfm, gold.report_customer_churn |
| `serving.v_rfm_latest` | retired from the Power BI model (contract change 4); kept in the database | | |
| `serving.v_churn_latest` | retired from the Power BI model (contract change 4); kept in the database | | |
| `serving.v_segment_summary` | a segment | rfm_segment, customers, pct_customers, revenue, pct_revenue, avg_orders | gold.v_segment_summary |
| `serving.v_dates` | a calendar day | full_date, week_start_date, is_partial_week, is_black_friday | gold.dim_date |
| `serving.v_cohort_retention` | a cohort week and a week since first order | cohort_week, weeks_since, cohort_size, buyers, retention_pct, is_partial_cohort, is_partial_observation | gold.v_cohort_retention |
| `serving.v_funnel` | a category group and a week | category_group, week_start_date, sessions_viewed, sessions_carted, sessions_purchased, view_to_cart_pct, view_to_purchase_pct | gold.v_funnel_category_week |
| `serving.v_category_ranking` | a category group | category_group, revenue, pct_revenue, revenue_rank | gold.v_category_ranking |
| `serving.v_brand_ranking` | a brand | brand_name, revenue, sessions_viewed, sessions_purchased, conversion_pct, revenue_rank | gold.v_brand_ranking |
| `serving.v_cart_abandonment` | the overall summary (one row) | sessions_with_cart, abandoned_sessions, abandonment_pct, abandoning_customers, abandoned_cart_value | gold.v_cart_abandonment_summary |
| `serving.v_data_quality` | a data quality rule | rule_id, description, severity, rows_checked, rows_failed, status | audit.v_dq_scorecard |

Aggregate (E11-03):

| Table | Grain | Columns | Refreshed by |
|---|---|---|---|
| `serving.agg_events_daily` | a day, a category group, an event type | event_date, category_group, event_type, events, sessions | `serving.refresh_agg_events` (after the ETL) |

## Contract change 3 (approved): slow views stored as tables

`v_brand_ranking`, `v_funnel` and `v_cart_abandonment` scan the 110 million events on every read (about 6 minutes).
They are now stored in three tables, refreshed after the ETL. The view names and columns are unchanged, so Power BI
needs no change.

| View (unchanged name) | Stored in | Refreshed by |
|---|---|---|
| `serving.v_brand_ranking` | `serving.brand_ranking` | `serving.refresh_slow_tables` |
| `serving.v_funnel` | `serving.funnel_category_week` | `serving.refresh_slow_tables` |
| `serving.v_cart_abandonment` | `serving.cart_abandonment` | `serving.refresh_slow_tables` |

Script: `sql_serving/serving_tables.sql`. Called automatically by `audit.run_full_etl` (step "serving tables").

## Refresh and dependencies (E11-05)

Run in this order. Each step depends on the one before it.

1. `EXEC audit.run_full_etl;`: rebuilds the gold layer (dimensions and facts).
2. `EXEC gold.calc_rfm @snapshot_date = '2019-12-01';`: RFM for the reporting date.
3. `EXEC gold.calc_churn @snapshot_date = '2019-12-01', @churn_days = 21;`: churn for the same date.
4. `EXEC serving.refresh_agg_events;` and `EXEC serving.refresh_slow_tables;`: rebuild the aggregate and the three stored views (depend on the facts, step 1). Both run automatically inside `audit.run_full_etl`.
5. Data quality: `EXEC audit.run_dq_checks;` (after steps 1 to 4), so the scorecard view shows the new run.

The views (steps 1 to 5) read live data, so they need no refresh of their own. Power BI then imports the views (or the aggregate) when its dataset is refreshed, after step 5.

## Notes for the reader

- The RFM and churn views show **one snapshot** (1 December 2019). The segment history is in `gold.dim_customer`
  and is not exposed in `serving` yet; that is a decision for the report, not a default.
- `v_customers` shows the current segment (1 December). Point-in-time segment analysis uses the orders,
  which carry the version valid on the order date.
- Monetary values are in currency units (decision D7).
- **16 and 17 November 2019 is a sales surge** (see issues_log.md, section 4). It is real activity and is kept
  in every view. Reports must annotate it, so the spike is not read as a data error.

## Contract change 2 (option 2, approved)

- Added `serving.v_products` (dimension). `v_order_lines` joins to it on `product_id`.
- Reason: brand and category become real dimensions in Power BI, defined once, instead of repeated text on each line.
- Approved by the product owner (you), 2026-12-08. View file: `sql_serving/serving_products.sql`.

## Contract change 4 (approved): clean model for Power BI

- `v_order_lines` now carries `customer_id` (links purchases to customers) and no longer carries `category_group` or `brand_name`.
  Those attributes come only from `v_products`, defined once.
- `v_customers` now carries the RFM and churn columns at the latest snapshot. One customer table replaces
  `v_customers`, `v_rfm_latest` and `v_churn_latest` in the model.
- `v_rfm_latest` and `v_churn_latest` are removed from the Power BI model. They remain in the database, so nothing breaks.
- Script: `sql_serving/serving_model_v4.sql`. Checks: 1,659,703 lines, 697,470 customers, distinct = rows, 0 lines without customer.

## Sign-off

| Item | Decision | Signed off by | Date |
|---|---|---|---|
| View list and grains | Approved | Product owner (you) | 2026-12-02 |
| Refresh order | Approved | Product owner (you) | 2026-12-02 |
| RFM and churn at one snapshot only | Approved | Product owner (you) | 2026-12-02 |

## 7. Import versus DirectQuery test (E11-06)

Object: `serving.v_orders` (1,402,758 rows), with a line chart of the sum of `order_value` by `order_date`.
Method: Power BI Desktop, connected as `test_powerbi` (the reader login). Draw times from Performance analyzer.
The first draw of each session is cold (reads from disk or the connection) and is excluded from the median.

| Measure | Import | DirectQuery |
|---|---|---|
| `.pbix` file size | 10,498,420 bytes (10.0 MB), table visual | 17,044 bytes (16.6 KB), line chart |
| Refresh time | 15 s, 13 s, 13 s (median 13 s) | not applicable |
| Draw time, warm runs (ms) | 84, 84, 90, 86, 125 (median 86) | 64, 67, 70, 68 (median 67.5) |
| Draw time, cold first draw (ms) | 231 | 139, 152 |
| Load on SQL Server | only at refresh | one query per visual draw |
| Data freshness | as of the last refresh | current at each draw |

Decision: **Import**, for this project.

Reasons:
- The data changes at most once a day, and fits easily in about 10 MB.
- Draw speed does not separate the two modes for this chart (86 ms against 67.5 ms, both fast).
- Import keeps SQL Server free between refreshes; DirectQuery queries it on every visual draw.

When DirectQuery is the better choice: when the data must be current within minutes, or when the data is too large to import.

Limits of the test:
- One visual and one machine; the figures are indicative, not a benchmark.
- The Import file size was measured with a table visual; the line chart file was not saved separately.
- The data is a fixed historical period, so freshness was not tested.
| Contract change 2: v_products added | Approved | Product owner (you) | 2026-12-08 |
| Contract change 4: clean model (v_customers with RFM and churn, v_order_lines with customer_id) | Approved | Product owner (you) | 2026-12-08 |

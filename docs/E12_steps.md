# E12: Power BI Model, Step by Step

Project: E-commerce Customer Retention & RFM (SQL Server)
Source: the serving layer (`serving` schema, E11). The model is **Import** (decision E11-06).
Report file: `powerbi\retention_report.pbix` (saved in the repository's `powerbi` folder).
Model design: fact views (orders, order lines) joined to dimension views (dates, customers, products).

Rule for the whole epic: every measure is checked against a SQL result, and the SQL result is noted next to it.

## Tables in the model

| Table | Type | Grain (one row = one) | Rows (expected) |
|---|---|---|---|
| `v_orders` | Fact | an order | 1,402,758 |
| `v_order_lines` | Fact | a product bought in an order, with its customer | 1,659,703 |
| `v_dates` | Dimension | a day | 61 (days in the period) |
| `v_customers` | Dimension | a customer, with RFM and churn columns | 697,470 |
| `v_products` | Dimension | a product in the catalogue | 206,876 |
| `v_segment_summary`, `v_cohort_retention`, `v_funnel`, `v_category_ranking`, `v_brand_ranking`, `v_cart_abandonment`, `v_data_quality` | Standalone summaries | see the serving contract | not related |
| `agg_events_daily` | Standalone aggregate | a day, category group, event type | 2,460 |

---

## E12-01: Connect and import the serving views

**Goal:** a model that loads without errors.

**Do:**
1. New report, **Get data, SQL Server**, `localhost,1434`, database `ecommerce_rfm_dwh`, mode **Import**.
2. Login: Database tab, `test_powerbi`, the password set in SSMS.
3. Tick these 12 serving views and `agg_events_daily` (13 tables in total): `v_orders`, `v_order_lines`, `v_customers`, `v_products`, `v_dates`, `v_segment_summary`, `v_cohort_retention`, `v_funnel`, `v_category_ranking`, `v_brand_ranking`, `v_cart_abandonment`, `v_data_quality`. Do not tick `v_rfm_latest` or `v_churn_latest` (retired from the model, contract change 4).
4. **Load**.

**Note (contract change 3):** `v_brand_ranking`, `v_funnel` and `v_cart_abandonment` now read stored tables, so they
load in seconds. Their values are as of the last ETL run (`audit.run_full_etl`), not live.

**Check:** the Model view shows 13 tables and no warnings.

**Check (distinct customers):** a card with `Distinct customers = DISTINCTCOUNT ( v_customers[customer_id] )` must show
697,470, and stay at 697,470 after each refresh. (It must match the row count, since `customer_id` is unique in the view.)
The reader has UNMASK on `customer_id` (see `security.md`, masking decision); without it the values change on each refresh. Row counts as in the table above (`v_orders` 1,402,758; `v_order_lines` 1,659,703; `v_customers` 697,470; `v_products` 206,876).

---

## E12-02: Relationships

**Goal:** single-direction relationships, no ambiguity.

**Relationships to create (all single direction; the "one" side is listed first):**

| One side | Many side | Column | Cardinality |
|---|---|---|---|
| `v_dates` | `v_orders` | `full_date` to `order_date` | one to many |
| `v_dates` | `v_order_lines` | `full_date` to `order_date` | one to many |
| `v_customers` | `v_orders` | `customer_id` | one to many |
| `v_products` | `v_order_lines` | `product_id` | one to many |
| `v_customers` | `v_order_lines` | `customer_id` | one to many |

**Check:** no relationship is bi-directional. The Model view shows no ambiguous-path warning. The model has five relationships: two facts to `v_dates`, two facts to `v_customers` or `v_products` as above, and the purchase lines reach customers and products directly.

---

## E12-03: Date table, marked

**Goal:** the date table is marked, and time intelligence works.

**Do:**
1. In the Table view, select `v_dates`.
2. **Table tools, Mark as date table**, choose `full_date`.

**Check:** `v_dates` has one row per day (61). No duplicate dates. A card with `COUNTROWS(v_dates)` returns 61.

---

## E12-04: Base measures

**Goal:** revenue, orders, buyers and average order value, matching SQL.

**Measures (table `v_orders`, folder "Base"):**

```dax
Revenue = SUM ( v_orders[order_value] )
Orders = COUNTROWS ( v_orders )
Buyers = DISTINCTCOUNT ( v_orders[customer_id] )
Average order value = DIVIDE ( [Revenue], [Orders] )
```

**Check (SQL reference):**
- Revenue = 505,126,293.44
- Orders = 1,402,758
- Average order value = 505,126,293.44 / 1,402,758, about 360.1

**Cross-check:** the same revenue from the purchase lines, `SUM ( v_order_lines[price] )`, must also equal 505,126,293.44.

---

**Product measures (table `v_order_lines`, folder "Products"):**

```dax
Lines revenue = SUM ( v_order_lines[price] )
Lines sold = COUNTROWS ( v_order_lines )
Products sold = DISTINCTCOUNT ( v_order_lines[product_id] )
```

**Product check (SQL reference):** the sum of `Lines revenue` by `category_group` must equal the SQL ranking:
electronics 381,695,319.29 and unclassified 52,801,355.37. `Products sold` must not exceed 206,876.

---

## E12-05: Time-intelligence measures

**Goal:** week over week and rolling windows, validated against SQL.

**Measures (table `v_orders`, folder "Time"):**

```dax
Revenue last week = CALCULATE ( [Revenue], DATEADD ( v_dates[full_date], -7, DAY ) )
Revenue week over week % = DIVIDE ( [Revenue] - [Revenue last week], [Revenue last week] )
Revenue rolling 7 days = CALCULATE ( [Revenue], DATESINPERIOD ( v_dates[full_date], MAX ( v_dates[full_date] ), -7, DAY ) )
```

**Check (SQL reference):** for 25 November 2019, the value of `Revenue rolling 7 days` must equal this query:

```sql
SELECT CAST(SUM(order_value) AS decimal(18,2)) AS rolling_7_days
FROM serving.v_orders
WHERE order_date BETWEEN '2019-11-19' AND '2019-11-25';
```

---

## E12-06: Retention, churn and customer value

**Goal:** validated against the SQL cohort output.

**Measures:**

```dax
Cohort buyers = SUM ( v_cohort_retention[buyers] )
Cohort size = SUM ( v_cohort_retention[cohort_size] )
Retention % = DIVIDE ( [Cohort buyers], [Cohort size] )
Customers at risk = CALCULATE ( COUNTROWS ( v_customers ), v_customers[is_at_risk] = 1 )
Churned customers = CALCULATE ( COUNTROWS ( v_customers ), v_customers[churn_status] = "Churned" )
Average customer value = AVERAGE ( v_customers[revenue] )
```

**Check (SQL reference):**
- Churned customers at 1 December = 344,109 (21-day window).
- Customers at risk = 237,506 (Slipping 213,989 plus churned high value 23,517).
- Average customer value: compare with `SELECT AVG(revenue) FROM serving.v_customers`.
- Retention: the cohort of 7 October, week 1, must be 16.09% (`serving.v_cohort_retention`).

---

## E12-07: RFM segment, funnel and abandonment

**Goal:** segment totals reconcile.

**Measures:**

```dax
Segment customers = COUNTROWS ( v_customers )
Funnel view to purchase % = AVERAGE ( v_funnel[view_to_purchase_pct] )
Cart abandonment % = SELECTEDVALUE ( v_cart_abandonment[abandonment_pct] )
```

**Check:** a table of `v_customers[rfm_segment]` with `Segment customers` must total 697,470, and equal the sum of `customers` in `v_segment_summary`.

**Check after a refresh:** `Cart abandonment %` must equal 59.41 (the stored value). After any ETL run, confirm that the
stored tables were refreshed: `SELECT refreshed_at FROM serving.cart_abandonment;` must show the time of the last run.

---

## E12-08: Display folders and hidden columns

**Goal:** a clean field list.

**Do:**
1. Put each measure in a folder: Base, Time, Products, Customers, Funnel.
2. Hide the technical columns: `product_id` in `v_order_lines` and `v_products` (keys, used only by the relationship), `customer_id` in the views where it is only a key, and `refreshed_at` in `agg_events_daily`.
3. Keep visible: `order_date`, `category_group`, `brand_name`, `rfm_segment`, `churn_status`, and the measures.

**Check:** the field list shows business names only, with measures grouped in folders.

---

## E12-09: SQL versus DAX decision note

**Goal:** rules for where each calculation lives. Written to `docs/sql_vs_dax.md`.

**Content to write:**
- **In SQL (serving views):** anything that defines a business fact: orders, revenue, RFM, churn status, cohorts, data quality, the product and category attributes. These are reproducible and checked on the server.
- **In DAX (Power BI):** anything that depends on the user's selection: time windows, filters, comparisons, display totals.
- **Rule:** if a number must match SQL, it is computed in SQL. DAX only aggregates the views and applies the user's selection.

---

## E12-10: One definition per KPI

**Goal:** the DAX and SQL dictionaries agree. 

**Do:** in `docs/metric_dictionary.md`, add a column "Power BI measure" to each KPI, with the measure name. Each KPI has one row, one definition, one SQL source and one DAX measure.

**Check:** every KPI in the dictionary has both columns filled, and each DAX measure name in this file appears in the dictionary.

---

## Order of work

1. E12-01 (load the model).
2. E12-02 and E12-03 (relationships and the date table: the model must be right before any measure is written).
3. E12-04 to E12-07 (measures, each checked against SQL).
4. E12-08 (cleaning the field list).
5. E12-09 and E12-10 (documentation).

## Notes

- The report uses the test login `test_powerbi`. Before the report is shared, create a dedicated reader login that can read only `serving` (E9).
- The product dimension (`v_products`) was added by contract change 2, approved 2026-12-08 (see `serving_contract.md`).
- Contract change 4 (approved): `v_customers` holds RFM and churn, `v_order_lines` holds `customer_id`, and
  `v_rfm_latest` and `v_churn_latest` are removed from the model. Brand and category come only from `v_products`.
- Contract change 3 (approved): the brand ranking, funnel and cart abandonment views are stored tables, refreshed by
  `audit.run_full_etl`. The report shows the values as of the last refresh. Before publishing, run the ETL, then refresh
  the report in Power BI (**Home, Refresh**), so the report and the stored tables are from the same run.

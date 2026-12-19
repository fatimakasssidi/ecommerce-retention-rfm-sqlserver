# SQL versus DAX: where each calculation lives (E12-09)

Project: E-commerce Customer Retention & RFM (SQL Server, Power BI)

## The rule

- **SQL (serving views and tables):** anything that defines a business fact. Orders, revenue, customers, RFM,
  churn status, cohorts, funnel, cart abandonment, data quality. These are reproducible and checked on the server.
- **DAX (Power BI):** anything that depends on the user's selection. Time windows, filters, comparisons,
  display totals and the chosen grouping.
- **Test:** if a number must match a SQL result, it is computed in SQL, and DAX only aggregates it. If the number
  changes with what the user selects, it is a DAX measure.

## Examples from this project

| Calculation | Where | Why |
|---|---|---|
| Order value, customer, segment, churn status | SQL (`serving` views) | Business facts, checked against SQL |
| Revenue, orders, distinct customers | DAX (`Revenue`, `Orders`, `Distinct customers`) | Sums of the views, so they follow the user's filters |
| Average order value | DAX (`DIVIDE` of two measures) | Depends on the selection |
| Revenue rolling 7 days, week over week | DAX (time intelligence) | Depends on the date the user selects |
| Retention % | DAX over the stored cohort table | Simple division of two SQL values |
| Data quality status | SQL (`audit.v_dq_scorecard`) | A run result, not a selection |

## Consequences

- Each KPI has one definition in SQL, and at most one DAX measure that reads it (see `metric_dictionary.md`).
- The three stored tables (brand ranking, funnel, cart abandonment) are computed in SQL and refreshed by the ETL.
  DAX must not recompute them.
- A DAX measure that differs from its SQL reference is a bug in the measure, not in the data.

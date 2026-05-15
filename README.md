# DVD Rental Analysis — Pet Project

SQL analysis of the standard PostgreSQL `dvdrental` sample database.  
Real data: ~47 000 rows across 15 tables, covering May 2005 – February 2006.

## Setup

**1. Download the database**

Go to `postgresqltutorial.com/postgresql-getting-started/postgresql-sample-database/`  
Download `dvdrental.zip` and unzip it — you get `dvdrental.tar`.

**2. Create database and restore**

```bash
psql -U postgres -c "CREATE DATABASE dvdrental;"
pg_restore -U postgres -d dvdrental dvdrental.tar
```

**3. Run the analysis files**

```bash
psql -U postgres -d dvdrental -f 01_views.sql -f 02_queries.sql
```

---

## Schema (key tables)

```
country → city → address → customer
                              └─< rental >── inventory >── film >── film_category → category
                              └─< payment                              └─── film_actor    → actor
staff ──────────────────────────────┘
```

## Files

| File | Contents |
|---|---|
| `01_views.sql` | 4 views: rental detail, customer summary, film stats, staff monthly |
| `02_queries.sql` | 15 analytical queries on real data |

## Queries overview

| # | Query | Technique |
|---|---|---|
| 1 | Revenue by category with % share | `SUM() OVER ()` |
| 2 | Top customers by spend | `RANK()`, view |
| 3 | Top films by rental count | view |
| 4 | Monthly revenue + MoM diff | `LAG()` |
| 5 | Late returns rate per film | `FILTER (WHERE ...)` |
| 6 | Actor revenue ranking | multi-JOIN, `RANK()` |
| 7 | Inventory utilisation per store | ratio aggregation |
| 8 | Films never rented (dead stock) | `NOT EXISTS` |
| 9 | Customer segmentation by frequency | `CASE` bucketing |
| 10 | Revenue by country | `RANK() OVER ()` |
| 11 | Staff head-to-head comparison | `SUM() OVER ()` share |
| 12 | Running revenue by staff | `SUM() OVER (PARTITION BY ... ORDER BY)` |
| 13 | Film rating popularity | grouped aggregation |
| 14 | Month-1 retention (cohort) | two CTEs + LEFT JOIN |
| 15 | Executive dashboard | scalar subqueries |

## What makes this project different from the other two

- **Real data** — not generated; actual rental history with realistic patterns
- **15 tables with complex joins** — up to 6 tables in a single query
- **Business questions** — dead stock, overdue rentals, staff performance, retention
- **`NOT EXISTS`** and **`FILTER (WHERE ...)`** syntax shown on real data

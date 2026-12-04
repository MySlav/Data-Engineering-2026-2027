# Exercise 9 – Advanced SQL: JOINs, set operators, subqueries, CTE, PIVOT

Related to the Week 10 videos: **Advanced SQL Part 1** (JOINs, UNION, execution order), **Part 2** (JOIN variations, ANTI JOIN, set operators)
and **Part 3** (subqueries, PIVOT, CTE, recursive queries).
Environment: **SQL pod** (PostgreSQL 18 + pgAdmin 4), database **`transactional`** (the online shop of Exercise 7).

The exercise prepares you for the Week 10 assignment (customers and sales: `INNER JOIN` and `LEFT JOIN`) – section 7 of the script has tips for it.

## After this exercise you will be able to

* join two or more tables with `INNER JOIN`, read the ANSI and the old comma syntax, and explain why a join can multiply rows,
* explain the difference between the written and the executed order of a query (why an alias works in `ORDER BY` but not in `WHERE`),
* use `LEFT` / `RIGHT` / `FULL JOIN`, find rows without a pair (ANTI JOIN), and know when a condition belongs in `ON` and when in `WHERE`,
* combine query results with `UNION`, `UNION ALL`, `INTERSECT`, `EXCEPT` and compute the two-way difference of two tables,
* name the types of subqueries (scalar, list, table, `EXISTS`; correlated or not), explain the difference between `IN` and `EXISTS`,
  say why a correlated subquery in the `SELECT` list is usually better written as a `JOIN`,
  and avoid the traps of `IN`: `NOT IN` with a `NULL` in the list, and a column name that silently comes from the outer query,
* structure a query with CTEs (`WITH`), walk a hierarchy with `WITH RECURSIVE`, and pivot rows into columns with `crosstab`,
* use these queries for data engineering work: reconciling a source with a target, data-quality checks.

## Folder contents

| File | Description |
|---|---|
| `EX_9_prep.sql` | switches on the extension `tablefunc`, creates schema `ex9` with the small table `ex9.category_tree` and the function `ex9.check_task` – run it **once** |
| `EX_9_tasks.sql` | examples and tasks, section by section |

## How to start

1. **Start the SQL pod**: Podman Desktop → **Pods** → `postgres-pgadmin-pod` → **Start**.
   If you don't have it yet: [`environment/README.md`](../environment/README.md#starting-the-sql-pod).
2. Open **pgAdmin** at <http://localhost:8081> (login `admin@admin.com` / `admin`).
   Servers → *Algebra Bernays - Data Engineering* (database password: `mypassword`) → Databases → **`transactional`** → right-click → **Query Tool**.
3. **Preparation (once):** on GitHub open [`EX_9_prep.sql`](EX_9_prep.sql) → button **Copy raw file** (above the code) →
   paste into the Query Tool → **F5**. You must see `✅ Schema ex9, ex9.category_tree and ex9.check_task are ready.`
4. **Tasks:** copy [`EX_9_tasks.sql`](EX_9_tasks.sql) the same way into a (new) Query Tool and save it right away as
   **`EX_9_tasks_my_work.sql`** (disk icon → Save As).

## How to solve the tasks

The same as in Exercise 7:

* **▶️ EXAMPLE** – select the statement with the mouse and press **F5**. F5 without a selection runs the whole script – don't do that here.
* **🧩 TASK** – write your query between `$$` and `$$`:
  * result only: select **only your query** (the lines between `$$` and `$$`) → F5,
  * check: select **the whole block** from `SELECT ex9.check_task(` to `$$);` → F5.
* The check prints `✅ correct`, `❌` with an explanation (wrong number of rows, wrong values, an error in the query),
  or `🟡` if the rows are right but the order is not.
  Column names (`AS`) do not matter, but the columns must be **exactly those from the task, in that order**.
  The order of the rows is checked only in tasks that ask for a sort.
* **✏️ QUESTION** – write the answer in a comment (a line that starts with `--`).
* `crosstab` (section 6) takes its queries as text. Inside `check_task` write them between `$s$ … $s$` and `$c$ … $c$` – `$$` is already taken.

## Sections

| # | Section | Tasks | ≈ min |
|---|---|---|---|
| 0 | Setup – function `ex9.check_task` | 0 | 2 |
| 1 | `INNER JOIN`, table aliases and the execution order | 1.1 – 1.2 | 7 |
| 2 | `LEFT` / `RIGHT` / `FULL JOIN` and ANTI JOIN | 2.1 – 2.4 | 12 |
| 3 | Set operators: `UNION`, `UNION ALL`, `INTERSECT`, `EXCEPT` | 3.1 – 3.2 | 6 |
| 4 | Subqueries: types, `IN` vs `EXISTS`, the traps of `IN`, correlated subqueries | 4.1 – 4.2 | 12 |
| 5 | CTE (`WITH`) and recursive queries | 5.1 – 5.2 | 9 |
| 6 | PIVOT with `crosstab` | 6.1 | 5 |
| 7 | Warm-up for the Week 10 assignment | tips | 2 |
| 8 | ⭐ Optional tasks | 8.1 – 8.3 | for the fast ones, or at home |

The tasks do not depend on each other – if you get stuck, go on. Tasks marked ⭐ are optional. Nothing is submitted or graded – the checks tell you whether each query is right.

## Data

The shop of Exercise 7 (database `transactional`, schema `public`): 10 categories, 50 products, 104 customers, 512 orders,
1 333 order lines, 583 payments, 484 shipments. Not every row has a partner on the other side – some products were never sold,
some customers never ordered, some orders have no payment or no shipment, some orders have two payments. That is what makes JOINs interesting.

Two more tables you already know from Exercises 4 and 7:

* `raw.product_feed` – the product list of two suppliers exactly as delivered (Bronze: all text, SKUs in mixed case, one row without a SKU).
  Sections 2–4 compare it with our table `product`.
* `raw.customer_signup` – unvalidated sign-ups from CSV files.

`ex9.category_tree` (created by the prep script) puts our 10 categories into a small hierarchy for the recursive queries:

```
All products
├─ Computing ─┬─ Laptops, Networking
│             └─ Peripherals ── Monitors, Accessories
├─ Mobile ────── Smartphones, Tablets
├─ Entertainment ─ Audio, Gaming, Cameras
└─ Home ──────── Smart Home
```

**Cleaning up:** `DROP SCHEMA ex9 CASCADE;` removes the function and the category tree. The shop data is never changed.
The extension `tablefunc` may stay (`DROP EXTENSION tablefunc;` removes it).

# Exercise 10 – Window functions, GROUP BY extensions, EXPLAIN, data standardization

Related to the Week 11 videos: **Advanced SQL Part 4** (window functions), **Part 5** (GROUP BY extensions, execution plans,
query optimization) and **Data Standardization**.
Environment: **SQL pod** (PostgreSQL 18 + pgAdmin 4), database **`transactional`** (the online shop of Exercises 7 and 9).

Section 8 of the script is a warm-up for the Week 11 assignment (z-score and log scaling). The assignment calls this *standardization*;
in our lectures it is **data normalization** of numeric features (Week 12 videos). That is not the *data standardization* of the
Week 11 video, which brings formats and categories to one form (section 7). The section shows how to compute both methods in SQL
(with window functions or with aggregation). It also covers the Python libraries and why pandas and scikit-learn give slightly
different numbers (`ddof`).

## After this exercise you will be able to

* explain how a window function differs from `GROUP BY`, and what `OVER ()`, `PARTITION BY` and `ORDER BY` inside `OVER` do,
* explain why `ORDER BY` inside `OVER` turns a total into a running total (the default **frame**). You will also know how
  `RANGE` and `ROWS` differ when values are tied, and how to build a moving average with a frame of your own,
* explain how `ROW_NUMBER`, `RANK` and `DENSE_RANK` handle ties, and use `NTILE` and `PERCENT_RANK`,
* use `LAG` / `LEAD` / `FIRST_VALUE` / `LAST_VALUE` and avoid the `LAST_VALUE` frame trap,
* say where window functions run in the execution order: why they are not allowed in `WHERE`, and how to filter on them,
* use `ROLLUP`, `CUBE` and `GROUPING SETS`, and tell a subtotal row from a real `NULL` with `GROUPING()`,
* read an execution plan (`EXPLAIN`, `EXPLAIN ANALYZE`) and say when an index is used and when it is not,
* standardize categories, names and dates in SQL (mapping table, `CASE`, `regexp_replace`, `pg_input_is_valid`),
* use window functions for data engineering work: deduplication with `ROW_NUMBER`, duplicate checks with `count(*) OVER`,
  and gaps in time series with `LAG`.

## Folder contents

| File | Description |
|---|---|
| `EX_10_prep.sql` | creates schema `ex10` (a small table, a view, a big table for `EXPLAIN`) and the functions `ex10.check_task` and `ex10.check_answer`. Run it **once** |
| `EX_10_tasks.sql` | examples and tasks, section by section |

## How to start

1. **Start the SQL pod**: Podman Desktop → **Pods** → `postgres-pgadmin-pod` → **Start**.
   If you don't have it yet: [`environment/README.md`](../environment/README.md#starting-the-sql-pod).
2. Open **pgAdmin** at <http://localhost:8081> (login `admin@admin.com` / `admin`).
   Servers → *Algebra Bernays - Data Engineering* (database password: `mypassword`) → Databases → **`transactional`** → right-click → **Query Tool**.
3. **Preparation (once):** on GitHub open [`EX_10_prep.sql`](EX_10_prep.sql) → button **Copy raw file** (above the code) →
   paste into the Query Tool → **F5**. It takes a few seconds (it generates 400 000 rows). You must see
   `✅ Schema ex10 is ready: …`.
4. **Tasks:** copy [`EX_10_tasks.sql`](EX_10_tasks.sql) the same way into a new Query Tool and save it right away as
   **`EX_10_tasks_my_work.sql`** (disk icon → Save As).

## How to solve the tasks

Mostly the same as in Exercises 7 and 9:

* **▶️ EXAMPLE**: select the statement with the mouse and press **F5**. F5 without a selection runs the whole script, so don't do that here.
* **🧩 TASK**: write your query between `$$` and `$$`:
  * result only: select **only your query** (the lines between `$$` and `$$`) → F5,
  * check: select **the whole block** from `SELECT ex10.check_task(` to `$$);` → F5.
* **🔮 PREDICT / 🔍 CHOOSE** (new): read the query but **do not run it yet**. First write what you think it returns
  (numbers separated by commas, or a letter) between the quotes of `SELECT ex10.check_answer('1.P', '');`, select that line and press F5.
  If you are right, the check says ✅ and explains why. If you are wrong, it gives you a hint aimed at the typical mistake. After that, run the query below it and compare.
  Work it out on paper. Guessing teaches nothing, and the exam asks you to explain this behaviour, not to run it.
* The checks print `✅ correct`, `❌` with an explanation, or `🟡` if the rows are right but their order is not.
  Column names (`AS`) do not matter, but the columns must be **exactly those from the task, in that order**.
* **✏️ QUESTION**: write the answer in a comment (a line that starts with `--`). Questions marked *(exam style)* are worded the
  way the exam asks about window functions.

## Sections

| # | Section | Tasks | ≈ min |
|---|---|---|---|
| 0 | Setup: `ex10.check_task` and `ex10.check_answer` | 0 | 2 |
| 1 | Window functions: aggregates with `OVER`, `PARTITION BY`, `ORDER BY` and the frame | 1.P, 1.1, 1.2 | 12 |
| 2 | Ranking: `ROW_NUMBER`, `RANK`, `DENSE_RANK`, `NTILE`, `PERCENT_RANK` | 2.P, 2.1, 2.2 | 9 |
| 3 | Value functions: `LAG`, `LEAD`, `FIRST_VALUE`, `LAST_VALUE` | 3.Q, 3.1, 3.2 | 8 |
| 4 | Where window functions fit in the execution order | examples | 3 |
| 5 | `ROLLUP`, `CUBE`, `GROUPING SETS` | 5.1 | 6 |
| 6 | Execution plans: `EXPLAIN` and `EXPLAIN ANALYZE` | 6.P | 7 |
| 7 | Data standardization in SQL | 7.1 | 6 |
| 8 | Warm-up for the Week 11 assignment: normalization of numbers, z-score and log scaling (SQL + Python, `ddof`) | 8.P | 4 |
| 9 | ⭐ Optional tasks | 9.1 – 9.3 | for the fast ones, or at home |

The tasks do not depend on each other, so if you get stuck, go on. Nothing is submitted or graded; the checks tell you whether each answer is right.

## Data

| Table | What it is |
|---|---|
| `ex10.mini_order` | 8 orders of 2 customers (`customer_id, order_id, order_date, order_amount`), small enough to compute window functions by hand. Customer 1 has two orders on the same day and two orders of the same amount. |
| `ex10.orders` | a view with the same columns (+ `status`) for all 512 orders of the shop; `order_amount` = the sum of the order's items |
| `ex10.big_order` | 400 000 generated orders of 20 000 customers (about 30 MB), so that `EXPLAIN` has something to show. The shop tables are too small for an index to pay off. |
| `raw.customer_signup` | the unvalidated sign-ups of Exercise 7: countries written five ways, dates in four formats, duplicate rows |
| `raw.product_feed` | the supplier feed of Exercise 9: some SKUs were delivered again with a new price |
| `customer_order`, `order_item`, `product`, `category` | the shop tables of Exercises 7 and 9 |

## Check yourself – exam-style questions

The exam asks you to **explain** how window functions behave. After this exercise you should be able to answer these
in a few sentences, without writing a query:

1. What is the difference between `ROW_NUMBER()`, `RANK()` and `DENSE_RANK()`, and how does each one treat ties?
2. How does adding `ORDER BY` inside `OVER` change `SUM()`? What does one row represent with and without it?
3. Why is `ORDER BY` not needed when you add every customer's total spending to each of their orders? What would go wrong if you added it?
4. You need the amount of each customer's first order and their largest order. Which window functions would you use, and how does `ORDER BY` affect each one?
5. A "top 3 per category" query returns 4 rows for one category. Why, and what would you change?
6. Why is `ROW_NUMBER()` safer than `RANK()` for deduplication?
7. Why can't a window function be used in `WHERE`, and how do you still filter on its result?
8. What can `LAG()` tell you about a time series or about the loads of a pipeline?
9. Why does `LAST_VALUE()` with `ORDER BY` often return the current row?
10. In a `ROLLUP` result, what does a `NULL` mean, and how do you tell it from a missing value in the data?

**Cleaning up:** `DROP SCHEMA ex10 CASCADE;` removes everything this exercise created. The shop data is never changed.

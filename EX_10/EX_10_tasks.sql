-- =====================================================================================
--  Data Engineering – Exercise 10: Window functions, GROUP BY extensions, EXPLAIN, data standardization
--  Database: transactional (the online shop of the SQL pod)      Tool: pgAdmin → Query Tool
--  Week 11 videos: Advanced SQL Part 4 (window functions) · Part 5 (GROUP BY extensions, execution plans,
--                  query optimization) · Data standardization
-- =====================================================================================
--
--  HOW TO WORK (the same as in Exercises 7 and 9)
--   1. Run EX_10_prep.sql once (in database transactional).
--   2. ▶️ EXAMPLE: select the statement with the mouse and press F5. Look at the result (or the error).
--      F5 without a selection runs the WHOLE script – don't do that here.
--   3. 🧩 TASK: write your query between $$ and $$.
--        – result only:  select ONLY your query (the lines between $$ and $$) → F5
--        – check:        select the WHOLE block from  SELECT ex10.check_task(  to  $$);  → F5
--      The check prints ✅ or explains what is wrong. Column names (AS) do not matter,
--      but the columns must be exactly those listed under "Columns", in that order.
--      The order of the rows matters only when the task asks for a sort.
--   4. 🔮 PREDICT / 🔍 CHOOSE: do NOT run the query yet. Write your answer between the quotes of
--      SELECT ex10.check_answer('…', '');  select that line → F5. Then run the query below it and compare.
--   5. ✏️ QUESTION: write the answer in a comment (a line that starts with --). Many are exam-style questions:
--      the exam asks you to EXPLAIN how window functions behave, not to write them.
--   6. Save your work: disk icon (Save As) → EX_10_tasks_my_work.sql
--
--  If you get stuck, go on – the tasks do not depend on each other. Nothing here changes the shop data.
--
--  TABLES (database transactional)                             PK = primary key, FK = foreign key
--    ex10.mini_order (customer_id, order_id, order_date, order_amount)          ← 8 rows, for computing by hand
--    ex10.orders     (customer_id, order_id, order_date, order_amount, status)  ← view: every shop order, order_amount = sum of its items
--    ex10.big_order  (id_big_order PK, customer_id, order_date, amount, status) ← 400 000 generated rows, for EXPLAIN (section 6)
--    category       (id_category PK, category_name)
--    product        (id_product PK, category_id FK, sku, product_name, price, active, created_at)
--    customer       (id_customer PK, first_name, last_name, email, phone, address, city, country, created_at, updated_at)
--    customer_order (id_customer_order PK, customer_id FK, order_date, status)
--    order_item     (id_order_item PK, customer_order_id FK, product_id FK, quantity, unit_price)
--    raw.product_feed    (load_id, loaded_at, supplier, sku, product_name, category, price_text, stock_text, feed_date)
--    raw.customer_signup (load_id, loaded_at, source_file, full_name, email, phone, city, country, signup_date, channel)
-- =====================================================================================



-- #####################################################################################
-- 0. Setup – functions ex10.check_task and ex10.check_answer   (≈ 2 min)
-- #####################################################################################
--   • Database: transactional. EX_10_prep.sql (run once) creates schema ex10 with two small tables, a view, one big table and two check functions.
--   • Same way of working as Exercises 7 and 9: ▶️ examples → select + F5, 🧩 tasks → your query between $$ and $$.
--   • NEW today: 🔮 PREDICT and 🔍 CHOOSE. Read a query, do NOT run it, and write what you think it returns.
--     Check the answer with ex10.check_answer, THEN run the query and see. Explaining what a window function does
--     (not writing it) is exactly what the exam asks – so take the predictions seriously, guessing teaches nothing.

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 0
--    Trial task: the solution is already written. Select the whole block (from SELECT ex10.check_task to $$);) and press F5.
--    If it says ✅, everything works.
--    Columns: orders, customers
SELECT ex10.check_task('0', $$
SELECT count(*) AS orders,
       count(DISTINCT customer_id) AS customers
FROM ex10.orders
$$);


-- #####################################################################################
-- 1. Window functions: aggregates with OVER, PARTITION BY, ORDER BY and the frame   (≈ 12 min)
-- #####################################################################################
--   • function(…) OVER (PARTITION BY … ORDER BY … frame)  – computed for EVERY row, over a "window" of related rows; rows are NOT collapsed
--   • GROUP BY: one row per group, the details are gone · window function: all rows stay, the aggregate is added as a new column
--   • OVER ()            – the window is the whole result
--   • PARTITION BY col   – a separate window for every value of col (like GROUP BY, but without collapsing); calculations restart in every partition
--   • ORDER BY inside OVER does TWO things: it orders the rows inside the partition AND it changes the default FRAME
--     without ORDER BY: frame = the whole partition                 → SUM is the TOTAL of the partition
--     with ORDER BY:    frame = from the first row up to the CURRENT row → SUM is a RUNNING total
--     the full default is RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW. RANGE treats rows with the SAME ORDER BY value
--     ("peers") as one step: they all enter the frame together. ROWS counts physical rows one by one.
--   • a frame of your own: ROWS BETWEEN 2 PRECEDING AND CURRENT ROW (moving average) · ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
--   • ORDER BY inside OVER does NOT sort the result – only the ORDER BY at the end of the query does (example 4.d)
--   • the lecture also lists FIRST() and LAST() among the aggregates – they don't exist in PostgreSQL (section 3)
--   • Tables of today (schema ex10, from the prep script) – the same columns as the typical exam question:
--     ex10.mini_order – 8 orders of 2 customers, small enough to compute by hand (customer_id, order_id, order_date, order_amount)
--     ex10.orders     – the same columns for all 512 orders of the shop, + status. order_amount = the sum of the order's items

-- ▶️ EXAMPLE 1.a  The mini table – look at it first, the predictions use it. Customer 1 has two orders on the same day (12 Jan)
--    and two orders of 200; customer 2 has two orders of 120.
SELECT * FROM ex10.mini_order ORDER BY customer_id, order_date, order_id;

-- ▶️ EXAMPLE 1.b  GROUP BY vs window function. GROUP BY returns 2 rows (one per customer); the window keeps all 8 rows and adds the
--    customer total to each of them – the detail and the aggregate side by side.
SELECT customer_id, sum(order_amount) AS customer_total
FROM ex10.mini_order
GROUP BY customer_id;

SELECT customer_id, order_id, order_amount,
       sum(order_amount) OVER (PARTITION BY customer_id) AS customer_total
FROM ex10.mini_order
ORDER BY customer_id, order_id;

-- ▶️ EXAMPLE 1.c  OVER () – the whole result is one window. The share of every order in the total revenue (no GROUP BY, no subquery).
SELECT order_id, order_amount,
       sum(order_amount) OVER ()                            AS total,
       round(100.0 * order_amount / sum(order_amount) OVER (), 1) AS share_pct
FROM ex10.mini_order
ORDER BY order_id;

-- -------------------------------------------------------------------------------------
-- 🔮 PREDICT 1.P   – do NOT run the query below before you answer
--    Customer 1 only. What does this column return for the 5 orders of customer 1, in the order
--    order_date, order_id (orders 1, 2, 3, 4, 5)?
--
--           sum(order_amount) OVER (PARTITION BY customer_id ORDER BY order_date)
--
--    Look at the mini table (example 1.a) and work it out on paper. Careful with 12 January.
--    Your answer: 5 numbers separated by commas, e.g. 1,2,3,4,5 – between the quotes, then select the line → F5
SELECT ex10.check_answer('1.P', '');
--    Now run this and compare with your answer:
SELECT customer_id, order_id, order_date, order_amount,
       sum(order_amount) OVER (PARTITION BY customer_id)                         AS no_order_by,
       sum(order_amount) OVER (PARTITION BY customer_id ORDER BY order_date)     AS running_range,
       sum(order_amount) OVER (PARTITION BY customer_id ORDER BY order_date, order_id
                               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_rows
FROM ex10.mini_order
ORDER BY customer_id, order_date, order_id;
-- ✏️ QUESTION 1.P  (exam style) Explain the difference between SUM() OVER (PARTITION BY customer_id) and the same with ORDER BY order_date added.
--    What does one row of each result represent, and which business question does each answer?
-- Answer: 

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 1.1
--    For every order of ex10.orders show the customer's total spending and the share of this order in it (in %, rounded to 1 decimal).
--    Columns: customer_id, order_id, order_amount, customer_total, share_pct
--    Tip: the same window twice; 512 rows.
SELECT ex10.check_task('1.1', $$

    -- write your query here

$$);
-- ✏️ QUESTION 1.1  (exam style) Why is ORDER BY not needed inside OVER in 1.1 – and what would happen to customer_total if you added
--    ORDER BY order_date? And what goes wrong with PARTITION BY customer_id, order_date?
-- Answer: 

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 1.2
--    Monthly revenue and its running total within each year (it starts again every January). The month as a date
--    (date_trunc('month', order_date)::date). Sorted by month.
--    Columns: month, revenue, running_total_year
--    Tip: step 1: a CTE with one row per month (GROUP BY). Step 2: the window over those rows:
--         sum(revenue) OVER (PARTITION BY the year ORDER BY month).
SELECT ex10.check_task('1.2', $$

    -- write your query here

$$);
-- ✏️ QUESTION 1.2  1.2 can also be written in ONE query, without the CTE:  sum(sum(order_amount)) OVER (…) … GROUP BY …  Why does a window
--    function over an aggregate work? (If you try it: inside OVER use exactly the GROUP BY expression, not its alias.)
-- Answer: 

-- ▶️ EXAMPLE 1.d  Moving average – the exam calculation (monthly sales 90, 120 … 270, 3-month moving average) done by the database.
--    ROWS BETWEEN 2 PRECEDING AND CURRENT ROW = this row and the two before it. WINDOW w AS (…) names a window once.
--    Careful: the first two months get the average of 1 and 2 values, NOT NULL. If you need a real 3-month average,
--    check how many rows the frame had (rows_in_frame).
SELECT month, sales,
       round(avg(sales) OVER w, 2)  AS ma3_partial,
       count(*)          OVER w     AS rows_in_frame,
       CASE WHEN count(*) OVER w = 3 THEN round(avg(sales) OVER w, 2) END AS ma3
FROM (VALUES (1, 90), (2, 120), (3, 150), (4, 180), (5, 210), (6, 240), (7, 270)) AS s(month, sales)
WINDOW w AS (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
ORDER BY month;

-- ▶️ EXAMPLE 1.e  💡 DATA QUALITY: count(*) OVER (PARTITION BY key) marks duplicates WITHOUT collapsing them.
--    The first query (GROUP BY … HAVING) only tells you WHICH emails repeat. The second shows EVERY duplicate row with all
--    its columns – so you can see that these are exact copies (the same file loaded twice), not two people with one email.
--    (The window can't go into WHERE – section 4 – so it is computed in a subquery and filtered outside.)
--    In a pipeline this is a test: "email is unique" = the second query returns 0 rows (dbt: the unique test, Exercise 8).
SELECT lower(trim(email)) AS email_clean, count(*)
FROM raw.customer_signup
GROUP BY lower(trim(email))
HAVING count(*) > 1;

SELECT *
FROM (SELECT load_id, source_file, full_name, lower(trim(email)) AS email_clean, signup_date,
             count(*) OVER (PARTITION BY lower(trim(email))) AS copies
      FROM raw.customer_signup) s
WHERE copies > 1
ORDER BY email_clean, load_id;


-- #####################################################################################
-- 2. Ranking: ROW_NUMBER, RANK, DENSE_RANK, NTILE, PERCENT_RANK   (≈ 9 min)
-- #####################################################################################
--   • ranking functions need ORDER BY inside OVER (it defines what "first" means); PARTITION BY restarts the numbering in every partition
--   • ROW_NUMBER()  – 1, 2, 3, 4 … always unique. Ties get DIFFERENT numbers in an order the database picks (not guaranteed, may change!)
--   • RANK()        – ties share a rank, then it SKIPS:  1, 2, 2, 4   (two silver medals → no bronze)
--   • DENSE_RANK()  – ties share a rank, no gaps:         1, 2, 2, 3
--   • NTILE(n)      – n groups as equal as possible; the first groups get the extra rows (10 rows, NTILE(4) → 3, 3, 2, 2)
--   • PERCENT_RANK() = (rank − 1) / (rows − 1) → 0 for the first, 1 for the last row; ties share the value
--   • a ranking can't go into WHERE – to keep "rank = 1" compute it in a CTE / subquery and filter outside (section 4)

-- -------------------------------------------------------------------------------------
-- 🔮 PREDICT 2.P   – do NOT run the query below before you answer
--    What does RANK() return for the 8 rows of the mini table? The rows in the order: customer_id, then order_amount
--    from the largest, then order_id.
--
--           rank() OVER (PARTITION BY customer_id ORDER BY order_amount DESC)
--    Your answer: 8 numbers separated by commas – between the quotes, then select the line → F5
SELECT ex10.check_answer('2.P', '');
--    Now run this and compare with your answer:
SELECT customer_id, order_id, order_amount,
       row_number() OVER (PARTITION BY customer_id ORDER BY order_amount DESC) AS row_number,
       rank()       OVER (PARTITION BY customer_id ORDER BY order_amount DESC) AS rank,
       dense_rank() OVER (PARTITION BY customer_id ORDER BY order_amount DESC) AS dense_rank
FROM ex10.mini_order
ORDER BY customer_id, order_amount DESC, order_id;
-- ✏️ QUESTION 2.P  (exam style) When would you use ROW_NUMBER, when RANK and when DENSE_RANK? One example each.
-- Answer: 

-- ▶️ EXAMPLE 2.a  NTILE and PERCENT_RANK: customers by total spending. NTILE(4) = quartiles (segment 1 = the top 25 %),
--    percent_rank = the relative position (0 = the best customer, 1 = the last one). Typical use: customer segmentation,
--    "top 10 %" reports, percentiles for outlier rules.
WITH per_customer AS (
    SELECT customer_id, sum(order_amount) AS total
    FROM ex10.orders
    GROUP BY customer_id
)
SELECT customer_id, total,
       ntile(4)       OVER (ORDER BY total DESC)                  AS quartile,
       round(percent_rank() OVER (ORDER BY total DESC)::numeric, 3) AS pct_rank
FROM per_customer
ORDER BY total DESC;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 2.1
--    The best-selling product of every category = the product with the most order lines (count of order_item rows).
--    If two products share the first place, show BOTH.
--    Columns: category_name, product_name, times_sold
--    Tip: GROUP BY category and product, rank inside the category (a window over the groups, like 1.2), keep rank 1 outside (CTE).
SELECT ex10.check_task('2.1', $$

    -- write your query here

$$);
-- ✏️ QUESTION 2.1  (exam style) 10 categories, but 2.1 returns 12 rows. Why? Run it with row_number() instead of rank(): which
--    products are now chosen for Tablets and Monitors, and would you trust that choice in a report?
-- Answer: 

-- ▶️ EXAMPLE 2.b  💡 DEDUPLICATION – the most common job of ROW_NUMBER in data engineering: keep ONE row per key.
--    raw.product_feed: 5 SKUs came again in the load of 20 Sep with a new price. We want the LATEST version of every SKU.
--    Pattern: number the rows inside every key from the newest (rn = 1) – keep rn = 1. The newest = the highest load_id here;
--    NOT feed_date – it is text in two formats ('01.09.2026.' and '2026-09-20'), and text sorts character by character.
--    (In dbt / Silver layers this is the usual "latest record per business key" model.)
SELECT load_id, upper(trim(sku)) AS sku, price_text, feed_date,
       row_number() OVER (PARTITION BY upper(trim(sku)) ORDER BY load_id DESC) AS rn
FROM raw.product_feed
WHERE upper(trim(sku)) IN ('ACC-0027', 'SMA-0036', 'MON-0018')
ORDER BY sku, rn;

SELECT count(*) AS rows_in_feed,
       count(*) FILTER (WHERE rn = 1) AS after_dedup
FROM (SELECT row_number() OVER (PARTITION BY upper(trim(sku)) ORDER BY load_id DESC) AS rn
      FROM raw.product_feed) f;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 2.2
--    Deduplicate raw.customer_signup: keep ONE row per cleaned email (lower(trim(email))) – the newest load
--    (the latest loaded_at; if loaded_at is the same, the higher load_id). Rows without an email are left out.
--    Columns: load_id, email_clean
--    Tip: the pattern of example 2.b; 41 rows.
SELECT ex10.check_task('2.2', $$

    -- write your query here

$$);
-- ✏️ QUESTION 2.2  (exam style) Replace row_number() with rank() in 2.2. How many rows now, and why? What does it teach you about
--    choosing the ORDER BY for deduplication?
-- Answer: 


-- #####################################################################################
-- 3. Value functions: LAG, LEAD, FIRST_VALUE, LAST_VALUE, NTH_VALUE   (≈ 8 min)
-- #####################################################################################
--   • LAG(col [, n [, default]])  – the value n rows BEFORE the current row inside the partition (n = 1 by default); none → NULL (or default)
--   • LEAD(col [, n [, default]]) – the value n rows AFTER
--   • FIRST_VALUE(col) / LAST_VALUE(col) / NTH_VALUE(col, n) – the first / last / n-th value IN THE FRAME
--     with ORDER BY the default frame ends at the CURRENT ROW → LAST_VALUE returns the current row (!)
--     fix: ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING – or FIRST_VALUE with ORDER BY … DESC
--   • ⚠️ the lecture slide lists FIRST() and LAST(): PostgreSQL has no such functions (neither do SQL Server, MySQL …) → example 3.b
--   • make the ORDER BY UNIQUE (order_date, order_id): with ties, LAG and FIRST_VALUE may pick a different row on every run

-- ▶️ EXAMPLE 3.a  LAG and LEAD on the mini table: the previous order's amount, the change, and the days until the next order.
--    The first order of each customer has no previous one → NULL; the last has no next one → NULL.
--    💡 In data engineering LAG finds GAPS in time series (a sensor that reports every minute: ts − LAG(ts) > 1 minute),
--    compares loads (today's row count vs yesterday's – a sudden drop = a broken load) and detects status changes.
SELECT customer_id, order_id, order_date, order_amount,
       lag(order_amount)  OVER w                AS prev_amount,
       order_amount - lag(order_amount) OVER w  AS change,
       lead(order_date)   OVER w - order_date   AS days_to_next
FROM ex10.mini_order
WINDOW w AS (PARTITION BY customer_id ORDER BY order_date, order_id)
ORDER BY customer_id, order_date, order_id;

-- ▶️ EXAMPLE 3.b  FIRST() does not exist (an error on purpose). FIRST_VALUE works; LAST_VALUE with the default frame returns the CURRENT row;
--    with the full frame it returns the real last order.
SELECT first(order_amount) OVER (PARTITION BY customer_id) FROM ex10.mini_order;

SELECT customer_id, order_id, order_date, order_amount,
       first_value(order_amount) OVER (PARTITION BY customer_id ORDER BY order_date, order_id) AS first_order,
       last_value(order_amount)  OVER (PARTITION BY customer_id ORDER BY order_date, order_id) AS last_default_frame,
       last_value(order_amount)  OVER (PARTITION BY customer_id ORDER BY order_date, order_id
                                       ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS last_order
FROM ex10.mini_order
ORDER BY customer_id, order_date, order_id;

-- -------------------------------------------------------------------------------------
-- 🔍 CHOOSE 3.Q   – do NOT run the query below before you answer
--    An analyst wanted "the largest order of the customer" next to every order. For customer 1 (orders 1 … 5 by date)
--    the column shows:   100, 200, 200, 300, 300.   Which expression produced it?
--
--       A)  max(order_amount) OVER (PARTITION BY customer_id)
--       B)  max(order_amount) OVER (PARTITION BY customer_id ORDER BY order_date)
--       C)  max(order_amount) OVER (ORDER BY order_date)
--    Your answer: one letter – between the quotes, then select the line → F5
SELECT ex10.check_answer('3.Q', '');
--    Now run this and compare with your answer:
SELECT customer_id, order_id, order_date, order_amount,
       max(order_amount) OVER (PARTITION BY customer_id)                     AS a,
       max(order_amount) OVER (PARTITION BY customer_id ORDER BY order_date) AS b,
       max(order_amount) OVER (ORDER BY order_date)                          AS c
FROM ex10.mini_order
ORDER BY customer_id, order_date, order_id;
-- ✏️ QUESTION 3.Q  (exam style) Why do the values of B change from row to row, and how would you get the customer's largest order in every row?
-- Answer: 

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 3.1
--    For every order of ex10.orders: the number of days since the same customer's previous order (NULL for the first order).
--    Two orders of the same day: the one with the smaller order_id counts as earlier.
--    Columns: customer_id, order_id, order_date, days_since_prev
--    Tip: order_date is a date: date − date = the number of days.
SELECT ex10.check_task('3.1', $$

    -- write your query here

$$);
-- ✏️ QUESTION 3.1  Why order_date, order_id in the ORDER BY and not just order_date?
-- Answer: 

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 3.2
--    One row per customer: the amount of the customer's FIRST order (the earliest order_date; same day → smaller order_id)
--    and the customer's LARGEST order amount.
--    Columns: customer_id, first_order_amount, max_order_amount
--    Tip: two windows with DIFFERENT OVER clauses in one SELECT, and DISTINCT to get one row per customer (93 rows).
--         (Without windows: a CTE with row_number = 1 for the first order, joined to a GROUP BY with max().)
SELECT ex10.check_task('3.2', $$

    -- write your query here

$$);
-- ✏️ QUESTION 3.2  (exam style) Explain how ORDER BY affects each of the two columns of 3.2.
-- Answer: 


-- #####################################################################################
-- 4. Where window functions fit in the execution order   (≈ 3 min)
-- #####################################################################################
--   • executed order: FROM / JOIN → WHERE → GROUP BY → HAVING → WINDOW functions → SELECT list → DISTINCT → ORDER BY → LIMIT
--   • so window functions are NOT allowed in WHERE, GROUP BY, HAVING (they don't exist yet) – they ARE allowed in SELECT and ORDER BY
--   • they see the rows AFTER WHERE and GROUP BY → you can rank groups: rank() OVER (ORDER BY sum(x) DESC), as in 1.2 and 2.1
--   • to filter on a window result: compute it in a CTE / subquery, filter in the outer query

-- ▶️ EXAMPLE 4.a  A window function in WHERE – an error on purpose.
SELECT order_id, order_amount
FROM ex10.orders
WHERE rank() OVER (ORDER BY order_amount DESC) <= 3;

-- ▶️ EXAMPLE 4.b  The fix: the window in a CTE, the filter outside. The 3 largest orders (rank, so ties would all be kept).
WITH ranked AS (
    SELECT order_id, customer_id, order_amount,
           rank() OVER (ORDER BY order_amount DESC) AS rnk
    FROM ex10.orders
)
SELECT * FROM ranked WHERE rnk <= 3 ORDER BY rnk;

-- ▶️ EXAMPLE 4.c  Windows over GROUP BY: every category with its revenue, its rank and its share of the total – in one query.
SELECT c.category_name,
       sum(oi.quantity * oi.unit_price)                                AS revenue,
       rank() OVER (ORDER BY sum(oi.quantity * oi.unit_price) DESC)    AS rnk,
       round(100 * sum(oi.quantity * oi.unit_price) / sum(sum(oi.quantity * oi.unit_price)) OVER (), 1) AS share_pct
FROM order_item oi
JOIN product  p ON p.id_product  = oi.product_id
JOIN category c ON c.id_category = p.category_id
GROUP BY c.category_name
ORDER BY c.category_name;

-- ▶️ EXAMPLE 4.d  ORDER BY inside OVER does not sort the output: the ranks are computed by amount, the rows come out by order_id.
SELECT order_id, order_amount, rank() OVER (ORDER BY order_amount DESC) AS rnk
FROM ex10.mini_order
ORDER BY order_id;


-- #####################################################################################
-- 5. GROUP BY extensions: ROLLUP, CUBE, GROUPING SETS   (≈ 6 min)
-- #####################################################################################
--   • GROUP BY ROLLUP (a, b)          → groups (a, b), (a), ()  – a hierarchy of subtotals + the grand total (year → quarter)
--   • GROUP BY CUBE (a, b)            → (a, b), (a), (b), ()  – every combination (2 columns → 4 groupings, 3 columns → 8)
--   • GROUP BY GROUPING SETS ((a), (b), ())  → exactly the groupings you list
--   • in a subtotal row the "rolled up" column is NULL. GROUPING(col) = 1 says: this NULL means "all values", not missing data
--   • without the extensions: several GROUP BY queries glued with UNION ALL – longer, and the table is read several times

-- ▶️ EXAMPLE 5.a  ROLLUP: revenue per year and quarter, the subtotal of every year and the grand total.
SELECT extract(year FROM order_date)::int    AS year,
       extract(quarter FROM order_date)::int AS quarter,
       sum(order_amount)                     AS revenue
FROM ex10.orders
GROUP BY ROLLUP (1, 2)
ORDER BY 1, 2;

-- ▶️ EXAMPLE 5.b  CUBE: orders per year and status – and also per status over all years (the rows with an empty year).
SELECT extract(year FROM order_date)::int AS year, status, count(*) AS orders
FROM ex10.orders
GROUP BY CUBE (1, 2)
ORDER BY 1, 2;

-- ▶️ EXAMPLE 5.c  GROUPING SETS: only the totals per year and per status (no combinations) + the grand total. GROUPING() labels the rows.
SELECT CASE WHEN GROUPING(extract(year FROM order_date)) = 0 THEN 'per year'
            WHEN GROUPING(status) = 0                       THEN 'per status'
            ELSE 'grand total' END                AS level,
       extract(year FROM order_date)::int AS year, status, count(*) AS orders
FROM ex10.orders
GROUP BY GROUPING SETS ((extract(year FROM order_date)), (status), ())
ORDER BY level, year, status;

-- ▶️ EXAMPLE 5.d  The NULL trap: in raw.customer_signup one row has NO country (NULL). With ROLLUP there are two rows with an empty country:
--    the real NULL group (1 signup) and the grand total (46). Only GROUPING() tells them apart.
SELECT country,
       GROUPING(country) AS is_total,
       count(*)          AS signups
FROM raw.customer_signup
GROUP BY ROLLUP (country)
ORDER BY is_total, country;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 5.1
--    Revenue (quantity × unit_price) per category and year, with ROLLUP: every category per year, the subtotal of every
--    category (all years) and the grand total.
--    Columns: category_name, year, revenue
--    Tip: 41 rows = 10 × 3 + 10 subtotals + 1. The year from customer_order.order_date.
SELECT ex10.check_task('5.1', $$

    -- write your query here

$$);
-- ✏️ QUESTION 5.1  (exam style) In the result of 5.1 some rows have NULL in year, one row has NULL in both columns. What does each mean, and
--    how would you print 'All years' / 'All categories' there instead of NULL – safely, even if the data had real NULLs?
-- Answer: 


-- #####################################################################################
-- 6. Execution plans: EXPLAIN and EXPLAIN ANALYZE   (≈ 7 min)
-- #####################################################################################
--   • EXPLAIN query          – shows the PLAN: how the database intends to run the query, with ESTIMATES. The query is NOT run.
--   • EXPLAIN ANALYZE query  – RUNS the query and adds the real numbers: actual time (ms), actual rows, loops
--     ⚠️ it really runs it: EXPLAIN ANALYZE DELETE … deletes the rows! (test it inside BEGIN; … ROLLBACK;)
--   • read the plan from the most indented line upwards; every node: cost=startup..total (abstract units), rows (estimate), width (bytes)
--   • Seq Scan – reads the whole table · Index Scan / Bitmap Index Scan – jumps to the rows through an index · Parallel … + Gather – several workers
--   • joins: Nested Loop, Hash Join, Merge Join · Sort, HashAggregate, Unique – for ORDER BY, GROUP BY, DISTINCT, UNION
--   • estimated rows far from actual rows → stale statistics → ANALYZE table_name;
--   • ex10.big_order (from the prep script): 400 000 generated orders of 20 000 customers. The shop tables are too small –
--     for 512 rows the planner reads the whole table anyway, an index would not pay off

-- ▶️ EXAMPLE 6.a  The plan BEFORE an index: find the orders of customer 42 (20 rows of 400 000). Look for Seq Scan and "Rows Removed by Filter"
--    in the second one. (The DROP makes the example repeatable.)
DROP INDEX IF EXISTS ex10.big_order_customer_idx;

EXPLAIN
SELECT * FROM ex10.big_order WHERE customer_id = 42;

EXPLAIN ANALYZE
SELECT * FROM ex10.big_order WHERE customer_id = 42;

-- ▶️ EXAMPLE 6.b  Create the index and look again: Index Scan or Bitmap Index Scan, and compare the Execution Time.
CREATE INDEX IF NOT EXISTS big_order_customer_idx ON ex10.big_order (customer_id);

EXPLAIN ANALYZE
SELECT * FROM ex10.big_order WHERE customer_id = 42;

-- -------------------------------------------------------------------------------------
-- 🔍 CHOOSE 6.P   – do NOT run the query below before you answer
--    The index on customer_id exists now (example 6.b). Which scan does the planner choose for these two queries?
--
--       (1)  SELECT * FROM ex10.big_order WHERE customer_id = 42;      -- 20 rows
--       (2)  SELECT * FROM ex10.big_order WHERE customer_id > 100;     -- 398 000 rows
--
--       A)  Seq Scan (the whole table)      B)  Index Scan or Bitmap Index Scan (through the index)
--    Your answer: two letters separated by a comma, for (1) and (2), e.g. a,a – between the quotes, then select the line → F5
SELECT ex10.check_answer('6.P', '');
--    Now run this and compare with your answer:
EXPLAIN SELECT * FROM ex10.big_order WHERE customer_id = 42;

EXPLAIN SELECT * FROM ex10.big_order WHERE customer_id > 100;
-- ✏️ QUESTION 6.P  (exam style) A table has an index on customer_id, yet the plan shows a Seq Scan. Give two possible reasons.
-- Answer: 

-- ▶️ EXAMPLE 6.c  A function on the indexed column hides it from the index: customer_id + 0 is not customer_id. The same happens with
--    WHERE upper(email) = … or WHERE order_date::date = … on an indexed column → Seq Scan.
EXPLAIN SELECT * FROM ex10.big_order WHERE customer_id + 0 = 42;

-- ▶️ EXAMPLE 6.d  UNION vs UNION ALL in the plan: UNION needs an extra step to remove duplicates (HashAggregate / Unique), UNION ALL just appends.
--    If the two sets can't overlap (or duplicates don't matter), UNION ALL is cheaper.
EXPLAIN SELECT city FROM customer UNION     SELECT city FROM raw.customer_signup;

EXPLAIN SELECT city FROM customer UNION ALL SELECT city FROM raw.customer_signup;

-- The optimization tips of the video, connected to what you have seen:
--   • indexes on the columns you filter and join on – and keep those columns "naked" in WHERE (6.c)
--   • SELECT only the columns you need (SELECT * reads and sends everything; it also breaks when the table changes)
--   • UNION ALL instead of UNION when you don't need the duplicates removed (6.d)
--   • EXISTS instead of IN for "is there at least one …", and NOT EXISTS instead of NOT IN (Exercise 9, section 4)
--   • no DISTINCT "just in case" – it often hides a JOIN that multiplies rows (Exercise 9, example 1.d)
--   • measure, don't guess: EXPLAIN ANALYZE before and after the change


-- #####################################################################################
-- 7. Data standardization (W11 video 3) – in SQL   (≈ 6 min)
-- #####################################################################################
--   • standardization = data from different sources brought to ONE format and ONE meaning: units, dates, category names, addresses, NULLs
--     (not to be confused with NORMALIZATION of numeric features – z-score, log scaling – in section 8 and the Week 12 videos)
--   • typical SQL tools: trim / upper / lower / initcap, replace / regexp_replace, CASE, a MAPPING TABLE + JOIN, to_date / ::date, NULLIF
--   • in the medallion architecture this is the step Bronze → Silver (Exercise 4; in dbt: the staging models of Exercise 8)
--   • while you develop, keep the raw value next to the clean one – you want to SEE what every rule did
--   • a value you can't standardize is not guessed: it becomes NULL and is REPORTED (a data-quality check), not silently "fixed"

-- ▶️ EXAMPLE 7.a  The problem: Croatia written five ways – in the raw sign-ups and even in our own customer table.
SELECT country, count(*) FROM raw.customer_signup GROUP BY country ORDER BY count(*) DESC;

SELECT country, count(*) FROM customer GROUP BY country ORDER BY count(*) DESC;

-- ▶️ EXAMPLE 7.b  A mapping table (here inline with VALUES; in a real pipeline a small table or a dbt seed) + LEFT JOIN on the cleaned value.
--    The second query is the data-quality check: values that the mapping does not know yet. Add them to the mapping –
--    a new spelling next month is one more row of data, not a change of code.
WITH country_map (raw_value, country_std) AS (
    VALUES ('HR', 'Croatia'), ('HRVATSKA', 'Croatia'), ('CROATIA', 'Croatia'), ('CRO', 'Croatia'),
           ('REPUBLIC OF CROATIA', 'Croatia'), ('AUSTRIA', 'Austria'), ('SLOVENIA', 'Slovenia')
)
SELECT s.country, m.country_std, count(*)
FROM raw.customer_signup s
LEFT JOIN country_map m ON m.raw_value = upper(trim(s.country))
GROUP BY s.country, m.country_std
ORDER BY m.country_std, s.country;

WITH country_map (raw_value, country_std) AS (
    VALUES ('HR', 'Croatia'), ('HRVATSKA', 'Croatia'), ('CROATIA', 'Croatia'), ('CRO', 'Croatia'),
           ('REPUBLIC OF CROATIA', 'Croatia'), ('AUSTRIA', 'Austria'), ('SLOVENIA', 'Slovenia')
)
SELECT DISTINCT s.country AS unmapped_value
FROM raw.customer_signup s
LEFT JOIN country_map m ON m.raw_value = upper(trim(s.country))
WHERE m.raw_value IS NULL;

-- ▶️ EXAMPLE 7.c  Names and cities: trim the spaces, one capitalisation (initcap), test values → NULL with NULLIF.
SELECT DISTINCT city AS raw_city,
       NULLIF(initcap(trim(city)), 'Test') AS city_std
FROM raw.customer_signup
ORDER BY city_std, raw_city;

-- ▶️ EXAMPLE 7.d  Dates in four formats → one (ISO, YYYY-MM-DD) → a real date. pg_input_is_valid (PostgreSQL 16+) turns impossible dates
--    (2026-13-01, 2026-04-31) into NULL instead of stopping the whole query with an error.
--    ⚠️ 02/02/2023, 11/12/2023, 12/01/2025: day/month or month/day? Here we know it is US style (MM/DD), because the same files
--    contain 04/13/2023 and 09/26/2026 (no 13th or 26th month). Always find such PROOF in the data – or ask the source.
WITH iso AS (
    SELECT load_id, signup_date,
           CASE
             WHEN signup_date ~ '^\d{4}-\d{2}-\d{2}$'      THEN signup_date                                                  -- 2023-03-09
             WHEN signup_date ~ '^\d{2}\.\d{2}\.\d{4}\.?$' THEN regexp_replace(signup_date, '^(\d{2})\.(\d{2})\.(\d{4})\.?$', '\3-\2-\1') -- 15.01.2023.
             WHEN signup_date ~ '^\d{2}/\d{2}/\d{4}$'      THEN regexp_replace(signup_date, '^(\d{2})/(\d{2})/(\d{4})$', '\3-\1-\2')       -- 04/13/2023 (US)
             WHEN signup_date ~ '^\d{1,2} [A-Za-z]+ \d{4}$' THEN to_char(to_date(signup_date, 'DD Month YYYY'), 'YYYY-MM-DD')             -- 1 May 2023
           END AS iso_text
    FROM raw.customer_signup
)
SELECT load_id, signup_date, iso_text,
       CASE WHEN pg_input_is_valid(iso_text, 'date') THEN iso_text::date END AS signup_dt
FROM iso
ORDER BY signup_dt NULLS FIRST, load_id;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 7.1
--    The number of sign-ups per standardized country: every spelling of Croatia → 'Croatia', and 'Austria', 'Slovenia'
--    in that form. Test values ('test') and missing countries → NULL. All 46 rows count (duplicates too).
--    Columns: country_std, signups
--    Tip: a CASE on upper(trim(country)), or the mapping table of example 7.b. 4 rows.
SELECT ex10.check_task('7.1', $$

    -- write your query here

$$);
-- ✏️ QUESTION 7.1  (exam style) Why is a mapping table usually better than a CASE expression for standardizing categories in a pipeline?
-- Answer: 


-- #####################################################################################
-- 8. Warm-up for the Week 11 assignment: normalization of numbers – z-score and log scaling   (≈ 4 min)
-- #####################################################################################
--   • The assignment: a simulated dataset with numerical features of your choice → "standardization" with the z-score and with log scaling.
--   • ⚠️ ONE WORD, TWO MEANINGS. What the assignment calls standardization, our lectures call DATA NORMALIZATION (Week 12 videos):
--     bringing NUMERIC features to a similar scale – linear (min-max) scaling, Z-score scaling, log scaling.
--     Section 7 (W11 video 3, DATA STANDARDIZATION) is something else: one FORMAT and one MEANING (Croatia / HR / CRO, dates, km vs miles).
--     Where the confusion comes from: in machine learning "standardization" usually means the z-score (scikit-learn: StandardScaler) and
--     "normalization" min-max scaling (MinMaxScaler); the lectures call all three methods normalization.
--     In the assignment and in the exam: name the METHOD ("z-score scaling", "log scaling") – then nobody can misunderstand you.
--   • The theory is in the Week 12 videos (video 1: linear and Z-score scaling, video 2: log scaling). The short version:
--     z-score:     z = (x − mean) / standard deviation  → mean 0, standard deviation 1, the unit disappears
--     good for roughly normal features (height, temperature); outliers stay outliers (|z| > 3)
--     log scaling: x' = ln(x)  → squeezes a long right tail (income, prices, order amounts, followers – power-law-like data)
--     only for x > 0: with zeros use ln(1 + x); negative values need something else
--   • Most of you will do it in Python – the Python way is in the comments at the end of this section. Here the same in SQL:
--     with WINDOW functions (avg() OVER (), stddev() OVER ()) or with AGGREGATION (the statistics once, then CROSS JOIN).

-- ▶️ EXAMPLE 8.a  z-score with window functions: the mean and the standard deviation of the whole column are added to every row with OVER ().
--    Here the feature is order_amount of ex10.orders (512 values).
SELECT order_id, order_amount,
       round((order_amount - avg(order_amount) OVER ()) / stddev_samp(order_amount) OVER (), 3) AS z
FROM ex10.orders
ORDER BY z DESC
LIMIT 10;

-- ▶️ EXAMPLE 8.b  The same with aggregation: compute the statistics ONCE in a CTE (one row) and CROSS JOIN it to every row.
--    Both give the same numbers; the window version is shorter, the CTE version makes the statistics visible (and reusable –
--    in a pipeline you store mean and sd of the TRAINING data and apply them to new data later).
WITH stats AS (
    SELECT avg(order_amount) AS mean, stddev_samp(order_amount) AS sd
    FROM ex10.orders
)
SELECT o.order_id, o.order_amount, round((o.order_amount - s.mean) / s.sd, 3) AS z
FROM ex10.orders o
CROSS JOIN stats s
ORDER BY z DESC
LIMIT 10;

-- ▶️ EXAMPLE 8.c  Check your result: the z-scores have mean 0 and standard deviation 1. ALWAYS check this in the assignment too.
SELECT round(avg(z), 6) AS mean_z, round(stddev_samp(z), 6) AS sd_z, round(min(z), 2) AS min_z, round(max(z), 2) AS max_z
FROM (SELECT (order_amount - avg(order_amount) OVER ()) / stddev_samp(order_amount) OVER () AS z
      FROM ex10.orders) t;

-- ▶️ EXAMPLE 8.d  Log scaling – and why order_amount needs it: the mean is far above the median (a long right tail) and the largest z-score is
--    huge. After ln() the mean and the median come close and the extreme z-score shrinks. ln(1 + x) would be needed for zeros.
SELECT 'raw'                 AS version,
       round(avg(x), 2) AS mean,
       round((percentile_cont(0.5) WITHIN GROUP (ORDER BY x))::numeric, 2) AS median,
       round(max((x - mean_x) / sd_x), 2) AS max_z
FROM (SELECT order_amount AS x, avg(order_amount) OVER () AS mean_x, stddev_samp(order_amount) OVER () AS sd_x FROM ex10.orders) r
UNION ALL
SELECT 'ln(x)', round(avg(x), 2),
       round((percentile_cont(0.5) WITHIN GROUP (ORDER BY x))::numeric, 2),
       round(max((x - mean_x) / sd_x), 2)
FROM (SELECT ln(order_amount) AS x, avg(ln(order_amount)) OVER () AS mean_x, stddev_samp(ln(order_amount)) OVER () AS sd_x FROM ex10.orders) l;

-- -------------------------------------------------------------------------------------
-- 🔍 CHOOSE 8.P   – do NOT run the query below before you answer
--    Eight values: 2, 4, 4, 4, 5, 5, 7, 9 (mean 5). Which standard deviation do you get from
--       (1) pandas:        df['x'].std()
--       (2) scikit-learn:  StandardScaler().fit(df[['x']])  (the one it divides by)
--
--       A)  2.000  (population, ddof = 0)      B)  2.138  (sample, ddof = 1)
--    Your answer: two letters separated by a comma, for (1) and (2) – between the quotes, then select the line → F5
SELECT ex10.check_answer('8.P', '');
--    Now run this and compare with your answer:
SELECT stddev_samp(x) AS divide_by_n_minus_1, stddev_pop(x) AS divide_by_n FROM (VALUES (2), (4), (4), (4), (5), (5), (7), (9)) AS v(x);
-- ✏️ QUESTION 8.P  Your pandas z-scores and your StandardScaler z-scores differ in the 3rd decimal. A bug? Which one is "right"?
-- Answer: 

-- ▶️ EXAMPLE 8.e  ddof – why pandas and scikit-learn give slightly different z-scores. The standard deviation can be computed two ways:
--      population:  divide by n       → SQL stddev_pop,  numpy np.std(x) (ddof=0), scikit-learn StandardScaler, scipy.stats.zscore
--      sample:      divide by n − 1   → SQL stddev / stddev_samp,  pandas Series.std() (ddof=1), np.std(x, ddof=1)
--    ddof = "delta degrees of freedom": the divisor is n − ddof. The sample version corrects for estimating the mean from the same data.
--    The ratio is sqrt(n / (n − 1)): for these 8 values 7 %, for 1 000 values 0.05 % – noticeable only for small data.
SELECT stddev_pop(x)              AS sd_population_ddof0,
       round(stddev_samp(x), 3)   AS sd_sample_ddof1,
       round((9 - avg(x)) / stddev_pop(x), 3)  AS z_of_9_ddof0,
       round((9 - avg(x)) / stddev_samp(x), 3) AS z_of_9_ddof1
FROM (VALUES (2), (4), (4), (4), (5), (5), (7), (9)) AS v(x);

-- PYTHON FOR THE ASSIGNMENT (Jupyter pod) – tips, not a solution
--   • Simulate the data with numpy:  rng = np.random.default_rng(42)
--       a normal-like feature:  height = rng.normal(170, 10, 1000)            → z-score fits
--       a skewed feature:       income = rng.lognormal(mean=7, sigma=0.8, size=1000)   → log scaling fits
--     (In SQL: random_normal(170, 10) and exp(random_normal(7, 0.8)) with generate_series(1, 1000) – PostgreSQL 16+.)
--   • z-score:  pandas   df['z'] = (df['x'] - df['x'].mean()) / df['x'].std()          (ddof=1)
--               scipy    scipy.stats.zscore(df['x'])                                   (ddof=0)
--               sklearn  StandardScaler().fit_transform(df[['x']])                     (ddof=0; 2-D input: df[['x']], not df['x'])
--   • log:      np.log(df['x'])  for x > 0  ·  np.log1p(df['x']) = ln(1 + x) when there are zeros
--               (sklearn: FunctionTransformer(np.log1p) inside a Pipeline; PowerTransformer for negative values – beyond this assignment)
--   • Show the effect: a histogram before and after (df['x'].hist() / plt.hist), and mean, std, min, max, skew() before and after.
--   • Write one sentence per feature: WHY z-score for this one and log for that one (the shape of the distribution).
--   • In a real pipeline: compute mean / sd on the TRAINING data only (fit) and apply them to new data (transform).


-- #####################################################################################
-- 9. ⭐ Optional tasks (for the fast ones, or at home)
-- #####################################################################################
--   • They combine several sections. The check works the same way.

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 9.1
--    ⭐ The 3-month moving average of the monthly revenue of ex10.orders (this month and the two before it), rounded to 2
--    decimals. NULL for the first two months (not enough history). Sorted by month.
--    Columns: month, revenue, ma3
--    Tip: example 1.d on the monthly revenue of 1.2.
SELECT ex10.check_task('9.1', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 9.2
--    ⭐ Customer segments: split the customers (with at least one order) into 4 groups by total spending with NTILE(4)
--    (group 1 = the biggest spenders). For every group: the number of customers, the smallest and the largest total. Sorted by group.
--    Columns: segment, customers, min_total, max_total
--    Tip: 93 customers → 24, 23, 23, 23.
SELECT ex10.check_task('9.2', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 9.3
--    ⭐ Gaps in the data: for every customer the longest break between two consecutive orders (in days). Show the 5 customers
--    with the longest break, the longest first (if equal: smaller customer_id first).
--    Columns: customer_id, longest_break_days
--    Tip: LAG as in 3.1, then max() per customer.
SELECT ex10.check_task('9.3', $$

    -- write your query here

$$);


-- The end. Save your work (Save) and close the Query Tool.
-- To clean up after this exercise:  DROP SCHEMA ex10 CASCADE;   (the shop data stays)

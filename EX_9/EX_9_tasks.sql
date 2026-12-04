-- =====================================================================================
--  Data Engineering – Exercise 9: Advanced SQL – JOINs, set operators, subqueries, CTE, PIVOT
--  Database: transactional (the online shop of the SQL pod)      Tool: pgAdmin → Query Tool
--  Week 10 videos: Part 1 (JOINs, UNION, execution order) · Part 2 (JOIN variations, ANTI JOIN, set operators)
--                  · Part 3 (subqueries, PIVOT, CTE, recursive queries)
-- =====================================================================================
--
--  HOW TO WORK (the same as in Exercise 7)
--   1. Run EX_9_prep.sql once (in database transactional).
--   2. ▶️ EXAMPLE: select the statement with the mouse and press F5. Look at the result (or the error).
--      F5 without a selection runs the WHOLE script – don't do that here.
--   3. 🧩 TASK: write your query between $$ and $$.
--        – result only:  select ONLY your query (the lines between $$ and $$) → F5
--        – check:        select the WHOLE block from  SELECT ex9.check_task(  to  $$);  → F5
--      The check prints ✅ or explains what is wrong. Column names (AS) do not matter,
--      but the columns must be exactly those listed under "Columns", in that order.
--      The order of the rows matters only when the task asks for a sort.
--   4. ✏️ QUESTION: write the answer in a comment (a line that starts with --).
--   5. Save your work: disk icon (Save As) → EX_9_tasks_my_work.sql
--
--  If you get stuck, go on – the tasks do not depend on each other. Nothing here changes the shop data.
--
--  TABLES (database transactional)                             PK = primary key, FK = foreign key
--    category       (id_category PK, category_name)
--    product        (id_product PK, category_id FK, sku, product_name, price, active, created_at)
--    customer       (id_customer PK, first_name, last_name, email, phone, address, city, country, created_at, updated_at)
--    customer_order (id_customer_order PK, customer_id FK, order_date, status)
--                    status: created, paid, shipped, delivered, cancelled, returned
--    order_item     (id_order_item PK, customer_order_id FK, product_id FK, quantity, unit_price)
--    payment        (id_payment PK, customer_order_id FK, payment_date, payment_method, amount, status)
--                    payment_method: Credit Card, PayPal, Bank Transfer   status: success, failed, refunded
--    shipment       (id_shipment PK, customer_order_id FK, shipment_date, delivery_date, carrier, tracking_number, status)
--    raw.product_feed    (load_id, loaded_at, supplier, sku, product_name, category, price_text, stock_text, feed_date)
--    raw.customer_signup (load_id, loaded_at, source_file, full_name, email, phone, city, country, signup_date, channel)
--    ex9.category_tree   (id_node PK, node_name, parent_id FK → id_node, category_id → category)   ← created by EX_9_prep.sql
--
--         category ──< product ──< order_item >── customer_order >── customer
--                                                      │
--                                         payment >────┴────< shipment          (──< = one-to-many)
-- =====================================================================================



-- #####################################################################################
-- 0. Setup – function ex9.check_task   (≈ 2 min)
-- #####################################################################################
--   • Database: transactional. EX_9_prep.sql (run once) creates schema ex9, the function ex9.check_task and a small category tree.
--   • Same way of working as Exercise 7: ▶️ examples → select + F5, 🧩 tasks → your query between $$ and $$.

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 0
--    Trial task: the solution is already written. Select the whole block (from SELECT ex9.check_task to $$);) and press F5.
--    If it says ✅, everything works.
--    Columns: orders, customers
SELECT ex9.check_task('0', $$
SELECT count(*) AS orders,
       count(DISTINCT customer_id) AS customers
FROM customer_order
$$);


-- #####################################################################################
-- 1. INNER JOIN, table aliases and the execution order   (≈ 7 min)
-- #####################################################################################
--   • FROM a JOIN b ON a.key = b.key   – INNER JOIN (the word INNER is optional): only rows that have a pair in BOTH tables
--   • table aliases (FROM customer c) keep it short; a column that exists in both tables MUST get its alias (c.id_customer)
--   • three syntaxes: ANSI  a JOIN b ON …  (use this) · old non-ANSI  FROM a, b WHERE …  · USING (col) – only if the column has the same name
--     in our shop the names differ (customer.id_customer ↔ customer_order.customer_id), so USING does not work here
--   • written order:  SELECT → FROM → JOIN → WHERE → GROUP BY → HAVING → ORDER BY → LIMIT
--   • executed order: FROM / JOIN → WHERE → GROUP BY → HAVING → SELECT → DISTINCT → ORDER BY → LIMIT

-- ▶️ EXAMPLE 1.a  Every order with the name of its customer (lecture: Orders ⋈ Customers).
SELECT o.id_customer_order, o.order_date, c.first_name, c.last_name
FROM customer_order o
JOIN customer c ON o.customer_id = c.id_customer;

-- ▶️ EXAMPLE 1.b  The same in the old non-ANSI syntax: tables separated by a comma, the join condition in WHERE.
--    Forget the WHERE and every order is paired with EVERY customer (a CROSS JOIN): 512 × 104 = 53 248 rows.
SELECT count(*) FROM customer_order o, customer c WHERE o.customer_id = c.id_customer;
SELECT count(*) FROM customer_order o, customer c;

-- ▶️ EXAMPLE 1.c  Three tables: the items of order 1 with the product name and its category.
SELECT oi.customer_order_id, p.product_name, c.category_name, oi.quantity, oi.unit_price
FROM order_item oi
JOIN product  p ON oi.product_id  = p.id_product
JOIN category c ON p.category_id  = c.id_category
WHERE oi.customer_order_id = 1;

-- ▶️ EXAMPLE 1.d  A JOIN can also MULTIPLY rows. An order can have several payments (e.g. failed + success, or success + refunded),
--    so after the JOIN such an order appears twice – and 19 orders without any payment disappear (INNER!).
--    Keep this in mind before you SUM something from the "one" side of a one-to-many join (⭐ 8.1).
SELECT count(*)                            AS joined_rows,
       count(DISTINCT o.id_customer_order) AS different_orders
FROM customer_order o
JOIN payment p ON p.customer_order_id = o.id_customer_order;

-- ▶️ EXAMPLE 1.e  Execution order in practice: an alias from SELECT does not exist yet in WHERE (an error) – but it does in ORDER BY.
SELECT product_name, price * 1.25 AS price_with_vat FROM product WHERE price_with_vat > 1000;
SELECT product_name, price * 1.25 AS price_with_vat FROM product ORDER BY price_with_vat DESC LIMIT 3;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 1.1
--    Show every product together with the name of its category.
--    Columns: product_name, category_name
SELECT ex9.check_task('1.1', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 1.2
--    Revenue per category: the sum of quantity × unit_price over all order items. The category with the highest revenue first.
--    Columns: category_name, revenue
--    Tip: three tables: order_item → product → category.
SELECT ex9.check_task('1.2', $$

    -- write your query here

$$);
-- ✏️ QUESTION 1.2  In 1.2 you may write ORDER BY revenue, but not WHERE revenue > 50000 (try it). Why? How do you keep only the categories above 50 000?
-- Answer: 


-- #####################################################################################
-- 2. LEFT / RIGHT / FULL JOIN and ANTI JOIN   (≈ 12 min)
-- #####################################################################################
--   • LEFT JOIN – ALL rows of the left table; where there is no pair, the columns of the right table are NULL
--   • RIGHT JOIN – the same from the other side (a RIGHT JOIN b = b LEFT JOIN a – most people only write LEFT)
--   • FULL JOIN – all rows of both tables, paired where possible
--   • ANTI JOIN = LEFT JOIN + WHERE right.key IS NULL  →  rows of the left table WITHOUT a pair
--   • count(*) counts rows, count(right.column) only the matched ones → 0 for rows without a pair
--   • a condition on the RIGHT table: in ON it only chooses the pairs; in WHERE it throws away the NULL rows → the LEFT JOIN becomes INNER

-- ▶️ EXAMPLE 2.a  How many times was each product sold? LEFT JOIN keeps the products that were never sold – compare the two counts at the top.
SELECT p.product_name,
       count(oi.id_order_item) AS times_sold,     -- 0 for products without a pair
       count(*)                AS wrong_count     -- 1 for them: the row exists, it is just full of NULLs
FROM product p
LEFT JOIN order_item oi ON oi.product_id = p.id_product
GROUP BY p.product_name
ORDER BY times_sold;

-- ▶️ EXAMPLE 2.b  ANTI JOIN: the products that were never sold. Run it without the WHERE line too and look at the NULL columns.
SELECT p.id_product, p.product_name, oi.id_order_item
FROM product p
LEFT JOIN order_item oi ON oi.product_id = p.id_product
WHERE oi.id_order_item IS NULL;

-- ▶️ EXAMPLE 2.c  RIGHT JOIN is a LEFT JOIN with the tables swapped – these two return the same rows.
SELECT p.product_name, oi.id_order_item FROM order_item oi RIGHT JOIN product p ON oi.product_id = p.id_product WHERE oi.id_order_item IS NULL;
SELECT p.product_name, oi.id_order_item FROM product p LEFT JOIN order_item oi ON oi.product_id = p.id_product WHERE oi.id_order_item IS NULL;

-- ▶️ EXAMPLE 2.d  The ON vs WHERE trap: every camera (category 9) and its number of orders in 2026.
--    First query: the date condition in ON → all 5 cameras; Sony ZV-1F (no sale in 2026) and Nikon (never sold) get 0.
--    Second query: the same condition in WHERE → the NULL rows are thrown away, only 3 cameras are left.
SELECT p.product_name, count(o.id_customer_order) AS orders_2026
FROM product p
LEFT JOIN order_item oi    ON oi.product_id = p.id_product
LEFT JOIN customer_order o ON o.id_customer_order = oi.customer_order_id AND o.order_date >= '2026-01-01'
WHERE p.category_id = 9
GROUP BY p.product_name;

SELECT p.product_name, count(o.id_customer_order) AS orders_2026
FROM product p
LEFT JOIN order_item oi    ON oi.product_id = p.id_product
LEFT JOIN customer_order o ON o.id_customer_order = oi.customer_order_id
WHERE p.category_id = 9 AND o.order_date >= '2026-01-01'
GROUP BY p.product_name;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 2.1
--    For EVERY customer show the number of their orders – customers who never ordered get 0.
--    Columns: id_customer, first_name, last_name, orders
--    Tip: example 2.a – which count?
SELECT ex9.check_task('2.1', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 2.2
--    For every customer from Austria show the number of their RETURNED orders ('returned') – 0 included.
--    Columns: id_customer, last_name, returned_orders
--    Tip: Austria has 3 customers, so the result has 3 rows. Where does the status condition go?
SELECT ex9.check_task('2.2', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 2.3
--    Data-quality check: which DELIVERED orders have no payment at all? Use an ANTI JOIN.
--    Columns: id_customer_order, order_date
SELECT ex9.check_task('2.3', $$

    -- write your query here

$$);
-- ✏️ QUESTION 2.3  2.3 is an empty result in a perfect world. In a pipeline, what would you do with such a query?
-- Answer: 

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 2.4
--    Reconciliation: the supplier feed raw.product_feed (Bronze, as delivered) should contain the same products as our
--    table product. Compare them on sku with a FULL JOIN and show only the rows WITHOUT a pair (on either side).
--    Columns: shop_sku, feed_sku   (product.sku, raw.product_feed.sku)
SELECT ex9.check_task('2.4', $$

    -- write your query here

$$);
-- ✏️ QUESTION 2.4  Look at the 16 rows of 2.4. Are these really 16 different products? What is going on?
-- Answer: 


-- #####################################################################################
-- 3. Set operators: UNION, UNION ALL, INTERSECT, EXCEPT   (≈ 6 min)
-- #####################################################################################
--   • they combine the RESULTS of two queries (rows), JOIN combines tables side by side (columns)
--   • both queries: the same number of columns, in the same order, with compatible types; the names come from the first query
--   • UNION – without duplicates · UNION ALL – with duplicates (and faster) · INTERSECT – in both · EXCEPT (Oracle: MINUS) – in the first, not in the second
--   • ORDER BY only once, at the very end; parentheses decide the order when you combine several operators
--   • unlike =, set operators treat two NULLs as equal

-- ▶️ EXAMPLE 3.a  UNION vs UNION ALL: cities of our customers together with the cities from the sign-ups in raw.customer_signup.
SELECT count(*) FROM (SELECT city FROM customer UNION     SELECT city FROM raw.customer_signup) u;
SELECT count(*) FROM (SELECT city FROM customer UNION ALL SELECT city FROM raw.customer_signup) u;

-- ▶️ EXAMPLE 3.b  INTERSECT and EXCEPT on the SKUs of the shop and of the supplier feed.
SELECT sku FROM product INTERSECT SELECT sku FROM raw.product_feed;      -- in both
SELECT sku FROM product EXCEPT    SELECT sku FROM raw.product_feed;      -- only in the shop

-- ▶️ EXAMPLE 3.c  Absolute (two-way) difference of two tables = (A EXCEPT B) UNION (B EXCEPT A). The parentheses are essential.
--    A column with a constant tells from which side a row comes.
(SELECT sku, 'only in shop' AS side FROM product
 EXCEPT
 SELECT sku, 'only in shop' FROM raw.product_feed)
UNION ALL
(SELECT sku, 'only in feed' FROM raw.product_feed
 EXCEPT
 SELECT sku, 'only in feed' FROM product)
ORDER BY side, sku;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 3.1
--    Which customers (customer_id) paid successfully at least once by 'Credit Card' AND at least once by 'PayPal'? Use INTERSECT.
--    Columns: customer_id
--    Tip: each side needs a JOIN – the payment knows the order, the order knows the customer.
SELECT ex9.check_task('3.1', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 3.2
--    The two-way difference between the SKUs of product and raw.product_feed AFTER cleaning the feed SKU
--    (remove the spaces with trim, unify the case with upper). Show just the SKUs.
--    Columns: sku
SELECT ex9.check_task('3.2', $$

    -- write your query here

$$);
-- ✏️ QUESTION 3.2  Write 3.2 with the plain sku (no upper/trim) – you get the 16 differences of 2.4. Now also remove the parentheses.
--    How many rows now, which ones are missing, and why?
-- Answer: 


-- #####################################################################################
-- 4. Subqueries: types, IN vs EXISTS, the traps of IN, correlated subqueries   (≈ 12 min)
-- #####################################################################################
--   • a subquery is a query in parentheses inside another query. TYPES by what it returns:
--     SCALAR – one row, one column: wherever one value fits (WHERE price > (SELECT avg(price) …), the SELECT list).
--     More than one row → an error; no row → NULL.
--     LIST   – one column, many rows: with IN / NOT IN
--     TABLE  – many columns and rows: in FROM / JOIN as a derived table – it MUST get an alias (or write it as a CTE, section 5)
--     EXISTS – returns nothing to use, it only answers "is there at least one row?"
--   • and by whether it depends on the outer query:
--     NON-CORRELATED – runs on its own, once (you can select it and run it alone)
--     CORRELATED     – uses a column of the outer query (p.id_product) → evaluated again for EVERY outer row; can't run alone
--   • x IN (SELECT col …)   – "is x in this LIST of values?" The subquery runs on its own and returns one column.
--   • EXISTS (SELECT 1 … WHERE inner.col = outer.col)   – "is there AT LEAST ONE such row?" Correlated; what it SELECTs does not matter,
--     it only asks whether a row exists, and it can stop at the first one found.
--   • IN and EXISTS give the same rows. NOT IN and NOT EXISTS do NOT – as soon as the list contains a NULL (trap 1 below).
--   • IN / EXISTS never repeat an outer row; a JOIN does (one row per pair) – for "which customers have …" use IN / EXISTS, not JOIN
--   • trap 2: inside a subquery, a column name that the inner table doesn't have is looked up in the OUTER query – no error, wrong result.
--     Always prefix columns with the table alias in subqueries (oi.product_id).
--   • avoid CORRELATED subqueries in the SELECT list (example 4.f):
--     • they run once per outer row – 50 products = 50 runs, and every such column is another 50 runs of the same filter
--     • PostgreSQL does not turn them into a join; a JOIN + GROUP BY reads the table once
--     • they must return exactly one row, and no row gives NULL (a sum of nothing) – easy to forget coalesce
--     • fine on a tiny table or in a one-off query; in a pipeline that runs every night on millions of rows, use a JOIN (or a CTE + JOIN)

-- ▶️ EXAMPLE 4.a  IN, EXISTS and JOIN for the same question: which customers have at least one returned order?
--    IN and EXISTS: 30 customers. JOIN: 43 rows – a customer with 2 returned orders appears twice (it would need DISTINCT).
SELECT count(*) FROM customer c WHERE c.id_customer IN (SELECT o.customer_id FROM customer_order o WHERE o.status = 'returned');
SELECT count(*) FROM customer c WHERE EXISTS (SELECT 1 FROM customer_order o WHERE o.customer_id = c.id_customer AND o.status = 'returned');
SELECT count(*) FROM customer c JOIN customer_order o ON o.customer_id = c.id_customer AND o.status = 'returned';

-- ▶️ EXAMPLE 4.b  Trap 1 – NOT IN and NULL. 3 is not in (1, 2), so the first query finds a row. Add a NULL to the list and nothing is found:
--    3 NOT IN (1, 2, NULL) means 3 <> 1 AND 3 <> 2 AND 3 <> NULL, and 3 <> NULL is unknown (not true). IN without NOT is safe.
SELECT 'found' AS result WHERE 3 NOT IN (1, 2);
SELECT 'found' AS result WHERE 3 NOT IN (1, 2, NULL);

-- ▶️ EXAMPLE 4.c  Trap 2 – the column from outside. order_item has no column id_product (it is product_id), so in the first query
--    id_product means product.id_product: the condition is always true → all 50 products instead of the 47 that were sold.
--    With aliases (third query) PostgreSQL reports the mistake instead of hiding it.
SELECT count(*) FROM product WHERE id_product IN (SELECT id_product FROM order_item);      -- 50, wrong, no error
SELECT count(*) FROM product WHERE id_product IN (SELECT product_id FROM order_item);      -- 47
SELECT count(*) FROM product p WHERE p.id_product IN (SELECT oi.id_product FROM order_item oi);   -- error: good!

-- ▶️ EXAMPLE 4.d  Scalar subquery in WHERE: products more expensive than the average product.
SELECT product_name, price
FROM product
WHERE price > (SELECT avg(price) FROM product)
ORDER BY price;

-- ▶️ EXAMPLE 4.e  Subquery in FROM: first the number of items per order, then the average of those numbers.
SELECT round(avg(items), 2) AS avg_items_per_order
FROM (SELECT customer_order_id, count(*) AS items
      FROM order_item
      GROUP BY customer_order_id) AS per_order;

-- ▶️ EXAMPLE 4.f  Correlated subqueries in SELECT vs. a JOIN – the same result, very different work. Select one statement at a time.
--    First query: two correlated subqueries per product. The never-sold products get revenue NULL (a sum of nothing), not 0.
--    Second query: one LEFT JOIN + GROUP BY (coalesce turns the NULL into 0).
--    Third and fourth: EXPLAIN ANALYZE shows HOW the database ran them. In the first plan look for "SubPlan 1", "SubPlan 2" and
--    loops=50: order_item (1 333 rows) is read 100 times. In the second plan it is read once (loops=1).
SELECT p.product_name,
       (SELECT count(*) FROM order_item oi WHERE oi.product_id = p.id_product)                 AS times_sold,
       (SELECT sum(oi.quantity * oi.unit_price) FROM order_item oi WHERE oi.product_id = p.id_product) AS revenue
FROM product p
ORDER BY revenue NULLS FIRST;

SELECT p.product_name,
       count(oi.id_order_item)                       AS times_sold,
       coalesce(sum(oi.quantity * oi.unit_price), 0) AS revenue
FROM product p
LEFT JOIN order_item oi ON oi.product_id = p.id_product
GROUP BY p.id_product, p.product_name
ORDER BY revenue;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT p.product_name,
       (SELECT count(*) FROM order_item oi WHERE oi.product_id = p.id_product),
       (SELECT sum(oi.quantity * oi.unit_price) FROM order_item oi WHERE oi.product_id = p.id_product)
FROM product p;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT p.product_name, count(oi.id_order_item), sum(oi.quantity * oi.unit_price)
FROM product p
LEFT JOIN order_item oi ON oi.product_id = p.id_product
GROUP BY p.id_product, p.product_name;

-- ▶️ EXAMPLE 4.g  Correlated subquery in WHERE (the lecture example): customers who placed more than one order.
SELECT c.first_name, c.last_name
FROM customer c
WHERE (SELECT count(*) FROM customer_order o WHERE o.customer_id = c.id_customer) > 1;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 4.1
--    Show the products that are more expensive than the average price of THEIR OWN category (a correlated subquery).
--    Columns: product_name, category_id, price
--    Tip: the inner query needs its own alias for product (e.g. p2) to tell the two apart.
SELECT ex9.check_task('4.1', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 4.2
--    Which products of the shop do NOT appear in the supplier feed (exact comparison of sku, as it is)? Use NOT EXISTS.
--    Columns: sku, product_name
SELECT ex9.check_task('4.2', $$

    -- write your query here

$$);
-- ✏️ QUESTION 4.2  Run the same with  WHERE p.sku NOT IN (SELECT sku FROM raw.product_feed) . Why 0 rows? How would you repair the NOT IN version?
-- Answer: 


-- #####################################################################################
-- 5. CTE (WITH) and recursive queries   (≈ 9 min)
-- #####################################################################################
--   • WITH name AS (SELECT …) SELECT … FROM name   – a named subquery, it exists only in this one statement
--   • several CTEs: WITH a AS (…), b AS (… FROM a …) SELECT …   – read top to bottom, like the steps of a pipeline
--   • a CTE can be used several times in the main query (a subquery would have to be repeated)
--   • WITH RECURSIVE name AS ( start query  UNION ALL  query that joins to name )   – repeats until the second part returns no rows
--   • schema ex9 has a small category tree:  ex9.category_tree (id_node, node_name, parent_id, category_id)
--     the leaves are our 10 shop categories (category_id), above them groups up to the root 'All products' (parent_id NULL)

-- ▶️ EXAMPLE 5.a  Customers with more orders than the average: the counts are written once in a CTE and used twice.
WITH per_customer AS (
    SELECT customer_id, count(*) AS orders
    FROM customer_order
    GROUP BY customer_id
)
SELECT customer_id, orders
FROM per_customer
WHERE orders > (SELECT avg(orders) FROM per_customer)
ORDER BY orders DESC, customer_id;

-- ▶️ EXAMPLE 5.b  A CTE joined to a table (lecture example): the total of every order, then joined to customer.
WITH order_total AS (
    SELECT customer_order_id, sum(quantity * unit_price) AS total
    FROM order_item
    GROUP BY customer_order_id
)
SELECT c.first_name, c.last_name, ot.customer_order_id, ot.total
FROM order_total ot
JOIN customer_order o ON o.id_customer_order = ot.customer_order_id
JOIN customer c       ON c.id_customer = o.customer_id
ORDER BY ot.total DESC
LIMIT 5;

-- ▶️ EXAMPLE 5.c  Recursion, the simplest case: numbers 1 to 5. Start: 1. Step: the previous row + 1, while n < 5.
WITH RECURSIVE numbers AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM numbers WHERE n < 5
)
SELECT n FROM numbers;

-- ▶️ EXAMPLE 5.d  Recursion DOWN the tree: start at the root, every step adds the children of the rows found so far.
SELECT * FROM ex9.category_tree ORDER BY id_node;

WITH RECURSIVE tree AS (
    SELECT id_node, node_name, 0 AS depth, node_name::text AS path
    FROM ex9.category_tree
    WHERE parent_id IS NULL                                  -- start: the root
    UNION ALL
    SELECT ch.id_node, ch.node_name, t.depth + 1, t.path || ' > ' || ch.node_name
    FROM ex9.category_tree ch
    JOIN tree t ON ch.parent_id = t.id_node                  -- step: the children of what we have
)
SELECT depth, path FROM tree ORDER BY path;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 5.1
--    Recursion UP the tree (the lecture's family-tree example): all ancestors of the node 'Monitors', with the level
--    (1 = its parent, 2 = the parent's parent, …). The nearest first.
--    Columns: node_name, level
--    Tip: start: the parent of 'Monitors'. Step: the parent of the row found in the previous step (p.id_node = a.parent_id).
SELECT ex9.check_task('5.1', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 5.2
--    With a CTE that computes the total of every order (sum of quantity × unit_price), show the orders whose total
--    is more than 3 times the average order total. The biggest first.
--    Columns: customer_order_id, total
SELECT ex9.check_task('5.2', $$

    -- write your query here

$$);


-- #####################################################################################
-- 6. PIVOT with crosstab (PostgreSQL)   (≈ 5 min)
-- #####################################################################################
--   • PIVOT turns the values of one column into columns: rows = one thing, columns = another, cells = a value
--   • PostgreSQL: crosstab(source_query, categories_query) from the extension tablefunc (the prep script enabled it)
--     source_query returns exactly 3 columns: row name, column name, value – and must be ORDER BY 1, 2
--     categories_query returns the list of columns; after AS you declare the result columns and their types
--   • the queries are TEXT – inside check_task write them in $s$ … $s$ and $c$ … $c$ (not $$, that is taken)
--   • the one-argument form crosstab(source_query) fills the columns from the left – if a value is missing, the next one slides into its place
--     (and it is strict about types: a varchar row name needs ::text when you declare it as text)

-- ▶️ EXAMPLE 6.a  Revenue per category (rows) and year (columns).
SELECT *
FROM crosstab(
    $s$ SELECT c.category_name, extract(year FROM o.order_date)::int, sum(oi.quantity * oi.unit_price)
        FROM order_item oi
        JOIN customer_order o ON o.id_customer_order = oi.customer_order_id
        JOIN product p        ON p.id_product = oi.product_id
        JOIN category c       ON c.id_category = p.category_id
        GROUP BY 1, 2
        ORDER BY 1, 2 $s$,
    $c$ VALUES (2024), (2025), (2026) $c$
) AS ct(category text, y2024 numeric, y2025 numeric, y2026 numeric);

-- ▶️ EXAMPLE 6.b  Without crosstab – a "manual" pivot with one aggregate per column (works in every database).
SELECT c.category_name,
       sum(oi.quantity * oi.unit_price) FILTER (WHERE extract(year FROM o.order_date) = 2024) AS y2024,
       sum(oi.quantity * oi.unit_price) FILTER (WHERE extract(year FROM o.order_date) = 2025) AS y2025,
       sum(oi.quantity * oi.unit_price) FILTER (WHERE extract(year FROM o.order_date) = 2026) AS y2026
FROM order_item oi
JOIN customer_order o ON o.id_customer_order = oi.customer_order_id
JOIN product p        ON p.id_product = oi.product_id
JOIN category c       ON c.id_category = p.category_id
GROUP BY c.category_name
ORDER BY c.category_name;

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 6.1
--    With crosstab: the number of orders per status (rows) and year (columns 2024, 2025, 2026), sorted by status.
--    Where there are no orders, leave NULL.
--    Columns: status, y2024, y2025, y2026
SELECT ex9.check_task('6.1', $$

    -- write your query here

$$);
-- ✏️ QUESTION 6.1  Run 6.1 with the one-argument form crosstab($s$ … $s$) (no categories query). First it complains about the type:
--    this form wants exactly the declared types, so write status::text in the source query. Then look at the row 'created'. What happened?
-- Answer: 


-- #####################################################################################
-- 7. Warm-up for the Week 10 assignment (customers and sales)   (≈ 2 min)
-- #####################################################################################
--   • The assignment uses two tables of your own, CUSTOMER and SALES. Same steps as in Exercise 7, section 7:
--   • CREATE TABLE → INSERT a few rows → the queries. Today's sections 1 and 2 are the queries you need.

-- TIPS FOR THE WEEK 10 ASSIGNMENT
--   • Create both tables yourself (in schema ex9 or your own) and give them keys: CUSTOMER_ID is the primary key of CUSTOMER and
--     a foreign key in SALES (REFERENCES). Create CUSTOMER first – SALES points to it. (Which INSERT would the FK refuse?)
--   • Insert data that TESTS your queries: at least one customer with several sales, and at least one customer with no sales.
--     If every customer has a sale, an INNER JOIN and a LEFT JOIN return the same rows and you can't see that the query is right.
--   • Write in a comment how many rows you expect from each query BEFORE you run it, then compare.
--   • "Sales with customer info": a customer with 3 sales appears 3 times – that is correct (example 1.d). Use table aliases and
--     choose the columns on purpose; a SELECT * with two CUSTOMER_ID columns is not a good report.
--   • "Customers with no sales": a LEFT JOIN alone lists ALL customers. Which column is NULL exactly for the rows without a pair
--     (example 2.b)? Test a column that can never be NULL in a real sale.
--   • Submit the CREATE TABLEs, the INSERTs and the queries in one .sql file that runs from top to bottom without errors.


-- #####################################################################################
-- 8. ⭐ Optional tasks (for the fast ones, or at home)
-- #####################################################################################
--   • They combine several sections. The check works the same way.

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 8.1
--    ⭐ For every order status: the number of orders, the value of their items (quantity × unit_price) and the sum of their
--    SUCCESSFUL payments. Statuses A→Z. Careful: joining order_item AND payment to the order at the same time multiplies rows
--    (example 1.d) – aggregate each table first (CTE or subquery), then join. Orders with no successful payment count with 0 paid.
--    Columns: status, orders, items_value, paid
SELECT ex9.check_task('8.1', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 8.2
--    ⭐ Revenue per top-level group of the category tree (the children of 'All products'): walk down the tree with a
--    recursive CTE, remember for every node its top-level group, then join the leaves to product and order_item. The biggest first.
--    Columns: top_group, revenue
SELECT ex9.check_task('8.2', $$

    -- write your query here

$$);

-- -------------------------------------------------------------------------------------
-- 🧩 TASK 8.3
--    ⭐ Customers who ordered in EACH of the years 2024, 2025 and 2026. Show their names, sorted by last name, then first name.
--    Columns: first_name, last_name
--    Tip: INTERSECT of three year lists in a subquery, or GROUP BY customer_id HAVING count(DISTINCT year) = 3.
SELECT ex9.check_task('8.3', $$

    -- write your query here

$$);


-- The end. Save your work (Save) and close the Query Tool.
-- To clean up after this exercise:  DROP SCHEMA ex9 CASCADE;   (the shop data stays; the extension tablefunc may stay too)

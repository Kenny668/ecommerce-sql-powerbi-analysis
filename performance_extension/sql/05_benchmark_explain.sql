-- =========================================================
-- 规模化测试：Benchmark 与 EXPLAIN 索引实验
--
-- 实验目标：
-- 1. 比较数据规模扩大后两类查询的实际耗时
-- 2. 使用 EXPLAIN 观察创建 order_id 索引前后的执行计划
-- 3. 验证“索引被使用”不等于整条 SQL 一定更快
--
-- 使用说明：
-- 1. 先执行对应规模的数据生成脚本
-- 2. 本脚本应从 order_items_scale.order_id 无索引的状态开始
-- 3. 每组查询第 1 次为预热，后 3 次为正式测试
-- 4. 在 MySQL Workbench 中记录 3 次正式测试的中位数
--
-- 如果曾执行过本脚本，需要重新测试无索引状态，请先手动执行：
-- DROP INDEX idx_order_items_order_id ON order_items_scale;
-- =========================================================

USE ecommerce_scale_test;


-- =========================================================
-- 0. 确认测试规模和当前索引状态
-- =========================================================

SELECT COUNT(*) AS orders_count
FROM orders_scale;

SELECT COUNT(*) AS order_items_count
FROM order_items_scale;

SHOW INDEX FROM order_items_scale;


-- =========================================================
-- 1. 无 order_id 索引：点查询 EXPLAIN
-- 重点观察 type、possible_keys、key 和 rows
-- =========================================================

EXPLAIN
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;


-- =========================================================
-- 2. 无 order_id 索引：点查询 Benchmark
-- 第 1 次预热，后 3 次为正式测试
-- =========================================================

-- Warm-up
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;

-- Run 1
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;

-- Run 2
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;

-- Run 3
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;


-- =========================================================
-- 3. 无 order_id 索引：JOIN + 聚合 EXPLAIN
-- 重点观察两张表的访问顺序、type、key 和 rows
-- =========================================================

EXPLAIN
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;


-- =========================================================
-- 4. 无 order_id 索引：JOIN + 聚合 Benchmark
-- 第 1 次预热，后 3 次为正式测试
-- =========================================================

-- Warm-up
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;

-- Run 1
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;

-- Run 2
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;

-- Run 3
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;


-- =========================================================
-- 5. 创建 order_id 二级索引
-- =========================================================

CREATE INDEX idx_order_items_order_id
ON order_items_scale(order_id);

SHOW INDEX FROM order_items_scale;


-- =========================================================
-- 6. 有 order_id 索引：点查询 EXPLAIN
-- 与第 1 部分比较 type、key 和 rows
-- =========================================================

EXPLAIN
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;


-- =========================================================
-- 7. 有 order_id 索引：点查询 Benchmark
-- 第 1 次预热，后 3 次为正式测试
-- =========================================================

-- Warm-up
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;

-- Run 1
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;

-- Run 2
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;

-- Run 3
SELECT
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
FROM order_items_scale
WHERE order_id = 124713;


-- =========================================================
-- 8. 有 order_id 索引：JOIN + 聚合 EXPLAIN
-- 与第 3 部分比较 JOIN 顺序、type、key 和 rows
-- =========================================================

EXPLAIN
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;


-- =========================================================
-- 9. 有 order_id 索引：JOIN + 聚合 Benchmark
-- 第 1 次预热，后 3 次为正式测试
-- =========================================================

-- Warm-up
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;

-- Run 1
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;

-- Run 2
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;

-- Run 3
SELECT
    DATE_FORMAT(o.order_date, '%Y-%m') AS order_month,
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
ORDER BY order_month;

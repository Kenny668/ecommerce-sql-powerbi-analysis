-- 请先运行 01_setup_scale_test.sql，确保测试表为空
USE ecommerce_scale_test;

-- 生成636批订单数据，约300万条订单
INSERT INTO orders_scale (
    order_id,
    order_date,
    order_status
)
WITH RECURSIVE batches AS (
    SELECT 0 AS batch_no

    UNION ALL

    SELECT batch_no + 1
    FROM batches
    WHERE batch_no < 635
)
SELECT
    o.order_id + b.batch_no * 10000,
    o.order_date,
    o.order_status
FROM ecommerce_project.orders AS o
CROSS JOIN batches AS b;


-- 生成636批订单明细，约500万条订单明细
INSERT INTO order_items_scale (
    item_id,
    order_id,
    quantity,
    unit_price,
    discount_rate
)
WITH RECURSIVE batches AS (
    SELECT 0 AS batch_no

    UNION ALL

    SELECT batch_no + 1
    FROM batches
    WHERE batch_no < 635
)
SELECT
    oi.item_id + b.batch_no * 10000,
    oi.order_id + b.batch_no * 10000,
    oi.quantity,
    oi.unit_price,
    oi.discount_rate
FROM ecommerce_project.order_items AS oi
CROSS JOIN batches AS b;


-- 验证生成规模
SELECT COUNT(*) AS orders_count
FROM orders_scale;

SELECT COUNT(*) AS order_items_count
FROM order_items_scale;

-- 验证明细均能找到对应订单
SELECT COUNT(*) AS orphan_items
FROM order_items_scale AS oi
LEFT JOIN orders_scale AS o
    ON oi.order_id = o.order_id
WHERE o.order_id IS NULL;
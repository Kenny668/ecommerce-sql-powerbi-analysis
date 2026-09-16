USE ecommerce_scale_test;

-- =========================================================
-- 1. 创建月度销售额预聚合表
-- 粒度：一个月份一行
-- =========================================================

DROP TABLE IF EXISTS monthly_sales_summary;

CREATE TABLE monthly_sales_summary (
    order_month VARCHAR(7) NOT NULL,
    sales DECIMAL(18,2) NOT NULL,
    PRIMARY KEY (order_month)
);


-- =========================================================
-- 2. 第一次全量预聚合
-- 从订单和订单明细中计算所有月份的已完成销售额
-- =========================================================

INSERT INTO monthly_sales_summary (
    order_month,
    sales
)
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
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m');


-- =========================================================
-- 3. 查询预聚合结果
-- 后续报表可直接读取汇总表，而不必重新扫描全部历史明细
-- =========================================================

SELECT
    order_month,
    sales
FROM monthly_sales_summary
ORDER BY order_month;


-- =========================================================
-- 4. 模拟增量处理：只重新计算受影响月份 2025-12
-- =========================================================

SELECT
    ROUND(
        SUM(
            oi.quantity
            * oi.unit_price
            * (1 - oi.discount_rate)
        ),
        2
    ) AS recalculated_sales
FROM orders_scale AS o
JOIN order_items_scale AS oi
    ON o.order_id = oi.order_id
WHERE o.order_status = '已完成'
  AND o.order_date >= '2025-12-01'
  AND o.order_date < '2026-01-01';


-- =========================================================
-- 5. 使用标量子查询更新受影响月份
-- 将“重新计算 + 更新汇总表”合并为一条 SQL
-- =========================================================

UPDATE monthly_sales_summary
SET sales = (
    SELECT
        ROUND(
            SUM(
                oi.quantity
                * oi.unit_price
                * (1 - oi.discount_rate)
            ),
            2
        )
    FROM orders_scale AS o
    JOIN order_items_scale AS oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = '已完成'
      AND o.order_date >= '2025-12-01'
      AND o.order_date < '2026-01-01'
)
WHERE order_month = '2025-12';


-- =========================================================
-- 6. 验证增量更新结果
-- =========================================================

SELECT
    order_month,
    sales
FROM monthly_sales_summary
WHERE order_month = '2025-12';
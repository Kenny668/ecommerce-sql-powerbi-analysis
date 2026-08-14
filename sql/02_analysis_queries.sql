USE ecommerce_project;

/*
Project: E-commerce Business Analysis and Customer Value Segmentation
项目：电商经营分析与客户价值分层

Final scope / 最终范围：
1. Business Overview / 经营概览
2. Monthly Sales Performance / 月度销售表现
3. Category Sales Performance / 品类销售表现
4. Product Sales Performance / 商品销售表现
5. Regional Sales Performance / 地区销售表现
6. RFM Customer Value Analysis / RFM 客户价值分析

统一口径：
- 销售额仅统计 order_status = '已完成' 的订单。
- 销售额 = quantity * unit_price * (1 - discount_rate)。
- 金额展示保留 2 位小数；比例类指标按注释说明展示。
*/


-- ============================================================
-- 1. Business Overview
-- 经营概览
-- ============================================================
-- total_orders: 总订单数
-- completed_orders: 已完成订单数
-- cancelled_orders: 已取消订单数
-- refunded_orders: 已退款订单数
-- total_customers: 客户总数
-- total_sales: 已完成订单销售额
-- aov: 客单价 = 已完成订单销售额 / 已完成订单数

WITH order_status_summary AS (
    SELECT
        COUNT(*) AS total_orders,
        SUM(CASE WHEN order_status = '已完成' THEN 1 ELSE 0 END) AS completed_orders,
        SUM(CASE WHEN order_status = '已取消' THEN 1 ELSE 0 END) AS cancelled_orders,
        SUM(CASE WHEN order_status = '已退款' THEN 1 ELSE 0 END) AS refunded_orders
    FROM orders
),
customer_summary AS (
    SELECT
        COUNT(*) AS total_customers
    FROM customers
),
sales_summary AS (
    SELECT
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)) AS total_sales
    FROM orders o
    JOIN order_items oi USING (order_id)
    WHERE o.order_status = '已完成'
)
SELECT
    oss.total_orders,
    oss.completed_orders,
    oss.cancelled_orders,
    oss.refunded_orders,
    cs.total_customers,
    ROUND(ss.total_sales, 2) AS total_sales,
    ROUND(
        ss.total_sales / NULLIF(oss.completed_orders, 0),
        2
    ) AS aov
FROM order_status_summary oss
CROSS JOIN customer_summary cs
CROSS JOIN sales_summary ss;


-- ============================================================
-- 2. Monthly Sales Performance
-- 月度销售表现：环比增长与累计销售额
-- ============================================================
-- sales_month: 销售月份
-- monthly_orders: 月度已完成订单数
-- monthly_sales: 月度销售额
-- monthly_aov: 月度客单价
-- previous_month_sales: 上月销售额
-- mom_growth_rate: 月环比增长率（百分比）
-- running_total_sales: 累计销售额

WITH monthly_sales_summary AS (
    SELECT
        DATE_FORMAT(o.order_date, '%Y-%m') AS sales_month,
        COUNT(DISTINCT o.order_id) AS monthly_orders,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)) AS monthly_sales
    FROM orders o
    JOIN order_items oi USING (order_id)
    WHERE o.order_status = '已完成'
    GROUP BY DATE_FORMAT(o.order_date, '%Y-%m')
),
monthly_sales_with_previous AS (
    SELECT
        sales_month,
        monthly_orders,
        monthly_sales,
        monthly_sales / NULLIF(monthly_orders, 0) AS monthly_aov,
        LAG(monthly_sales) OVER (
            ORDER BY sales_month
        ) AS previous_month_sales
    FROM monthly_sales_summary
)
SELECT
    sales_month,
    monthly_orders,
    ROUND(monthly_sales, 2) AS monthly_sales,
    ROUND(monthly_aov, 2) AS monthly_aov,
    ROUND(previous_month_sales, 2) AS previous_month_sales,
    ROUND(
        (monthly_sales - previous_month_sales)
        / NULLIF(previous_month_sales, 0) * 100,
        2
    ) AS mom_growth_rate,
    ROUND(
        SUM(monthly_sales) OVER (
            ORDER BY sales_month
        ),
        2
    ) AS running_total_sales
FROM monthly_sales_with_previous
ORDER BY sales_month;


-- ============================================================
-- 3. Category Sales Performance
-- 品类销售表现
-- ============================================================
-- category_orders: 品类已完成订单数
-- category_quantity: 品类销量
-- category_sales: 品类销售额
-- sales_share: 品类销售额占比（百分比）
-- sales_rank: 品类销售额排名

WITH category_sales_summary AS (
    SELECT
        c.category_name,
        COUNT(DISTINCT CASE
            WHEN o.order_status = '已完成' THEN o.order_id
        END) AS category_orders,
        SUM(CASE
            WHEN o.order_status = '已完成' THEN oi.quantity
            ELSE 0
        END) AS category_quantity,
        SUM(CASE
            WHEN o.order_status = '已完成'
            THEN oi.quantity * oi.unit_price * (1 - oi.discount_rate)
            ELSE 0
        END) AS category_sales
    FROM categories c
    LEFT JOIN products p USING (category_id)
    LEFT JOIN order_items oi USING (product_id)
    LEFT JOIN orders o USING (order_id)
    GROUP BY c.category_name
)
SELECT
    category_name,
    category_orders,
    category_quantity,
    ROUND(category_sales, 2) AS category_sales,
    ROUND(
        category_sales / NULLIF(SUM(category_sales) OVER (), 0) * 100,
        2
    ) AS sales_share,
    RANK() OVER (
        ORDER BY category_sales DESC
    ) AS sales_rank
FROM category_sales_summary
ORDER BY sales_rank, category_name;


-- ============================================================
-- 4. Product Sales Performance
-- 商品销售表现（销售额 Top 10）
-- ============================================================
-- product_orders: 商品已完成订单数
-- product_quantity: 商品销量
-- product_sales: 商品销售额
-- avg_item_price: 平均成交单价 = 商品销售额 / 商品销量
-- sales_rank: 商品销售额排名
-- quantity_rank: 商品销量排名

WITH product_sales_summary AS (
    SELECT
        p.product_name,
        c.category_name,
        COUNT(DISTINCT o.order_id) AS product_orders,
        SUM(oi.quantity) AS product_quantity,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)) AS product_sales
    FROM orders o
    JOIN order_items oi USING (order_id)
    JOIN products p USING (product_id)
    JOIN categories c USING (category_id)
    WHERE o.order_status = '已完成'
    GROUP BY
        p.product_name,
        c.category_name
),
ranked_products AS (
    SELECT
        product_name,
        category_name,
        product_orders,
        product_quantity,
        product_sales,
        product_sales / NULLIF(product_quantity, 0) AS avg_item_price,
        RANK() OVER (
            ORDER BY product_sales DESC
        ) AS sales_rank,
        RANK() OVER (
            ORDER BY product_quantity DESC
        ) AS quantity_rank
    FROM product_sales_summary
)
SELECT
    product_name,
    category_name,
    product_orders,
    product_quantity,
    ROUND(product_sales, 2) AS product_sales,
    ROUND(avg_item_price, 2) AS avg_item_price,
    sales_rank,
    quantity_rank
FROM ranked_products
ORDER BY sales_rank, product_name
LIMIT 10;


-- ============================================================
-- 5. Regional Sales Performance
-- 地区销售表现
-- ============================================================
-- active_customers: 至少有 1 笔已完成订单的客户数
-- region_orders: 地区已完成订单数
-- region_sales: 地区销售额
-- region_aov: 地区客单价
-- sales_share: 地区销售额占比（百分比）
-- sales_rank: 地区销售额排名

WITH region_sales_base AS (
    SELECT
        r.region_name,
        COUNT(DISTINCT c.customer_id) AS active_customers,
        COUNT(DISTINCT o.order_id) AS region_orders,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)) AS region_sales
    FROM regions r
    JOIN customers c USING (region_id)
    JOIN orders o USING (customer_id)
    JOIN order_items oi USING (order_id)
    WHERE o.order_status = '已完成'
    GROUP BY r.region_name
),
region_sales_summary AS (
    SELECT
        region_name,
        active_customers,
        region_orders,
        region_sales,
        region_sales / NULLIF(region_orders, 0) AS region_aov,
        region_sales / NULLIF(SUM(region_sales) OVER (), 0) * 100 AS sales_share,
        RANK() OVER (
            ORDER BY region_sales DESC
        ) AS sales_rank
    FROM region_sales_base
)
SELECT
    region_name,
    active_customers,
    region_orders,
    ROUND(region_sales, 2) AS region_sales,
    ROUND(region_aov, 2) AS region_aov,
    ROUND(sales_share, 2) AS sales_share,
    sales_rank
FROM region_sales_summary
ORDER BY sales_rank, region_name;


-- ============================================================
-- 6.1 RFM Customer Segmentation Detail
-- RFM 客户价值分层明细
-- ============================================================
-- Recency: 距最近一次消费天数，越小越好
-- Frequency: 已完成订单数，越大越好
-- Monetary: 累计销售额，越大越好
-- r_score / f_score / m_score: 1-4 分，分数越高越好
-- customer_segment: 按综合评分划分的客户价值层级
-- 注意：本查询返回完整客户明细，不使用 LIMIT。

WITH customer_value_base AS (
    SELECT
        c.customer_id,
        c.customer_name,
        r.region_name,
        COUNT(DISTINCT o.order_id) AS completed_orders,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)) AS customer_sales,
        MAX(o.order_date) AS last_order_date
    FROM customers c
    JOIN regions r USING (region_id)
    JOIN orders o USING (customer_id)
    JOIN order_items oi USING (order_id)
    WHERE o.order_status = '已完成'
    GROUP BY
        c.customer_id,
        c.customer_name,
        r.region_name
),
analysis_date AS (
    SELECT
        MAX(order_date) AS analysis_date
    FROM orders
    WHERE order_status = '已完成'
),
customer_value_summary AS (
    SELECT
        cvb.customer_id,
        cvb.customer_name,
        cvb.region_name,
        cvb.completed_orders,
        cvb.customer_sales,
        cvb.last_order_date,
        DATEDIFF(ad.analysis_date, cvb.last_order_date) AS recency_days
    FROM customer_value_base cvb
    CROSS JOIN analysis_date ad
),
customer_rfm_scores AS (
    SELECT
        customer_id,
        customer_name,
        region_name,
        completed_orders,
        customer_sales,
        last_order_date,
        recency_days,
        NTILE(4) OVER (
            ORDER BY recency_days DESC, customer_id
        ) AS r_score,
        NTILE(4) OVER (
            ORDER BY completed_orders, customer_id
        ) AS f_score,
        NTILE(4) OVER (
            ORDER BY customer_sales, customer_id
        ) AS m_score
    FROM customer_value_summary
),
customer_rfm_total AS (
    SELECT
        customer_id,
        customer_name,
        region_name,
        completed_orders,
        customer_sales,
        last_order_date,
        recency_days,
        r_score,
        f_score,
        m_score,
        r_score + f_score + m_score AS rfm_total_score
    FROM customer_rfm_scores
),
segmented_customers AS (
    SELECT
        customer_id,
        customer_name,
        region_name,
        completed_orders,
        customer_sales,
        last_order_date,
        recency_days,
        r_score,
        f_score,
        m_score,
        rfm_total_score,
        NTILE(4) OVER (
            ORDER BY
                rfm_total_score DESC,
                customer_sales DESC,
                customer_id
        ) AS value_tier
    FROM customer_rfm_total
)
SELECT
    customer_id,
    customer_name,
    region_name,
    completed_orders,
    ROUND(customer_sales, 2) AS customer_sales,
    last_order_date,
    recency_days,
    r_score,
    f_score,
    m_score,
    rfm_total_score,
    CASE
        WHEN value_tier = 1 THEN '高价值客户'
        WHEN value_tier = 2 THEN '中高价值客户'
        WHEN value_tier = 3 THEN '中价值客户'
        ELSE '低价值客户'
    END AS customer_segment
FROM segmented_customers
ORDER BY
    value_tier,
    rfm_total_score DESC,
    customer_sales DESC,
    customer_id;


-- ============================================================
-- 6.2 Customer Segment Summary
-- 客户价值分层汇总
-- ============================================================
-- segment_customers: 分层客户数
-- customer_share: 分层客户数量占比（百分比）
-- segment_sales: 分层客户累计销售额
-- sales_share: 分层销售额占总销售额比例（百分比）
-- avg_customer_sales: 分层客户人均销售额
-- avg_completed_orders: 分层客户人均完成订单数
-- 说明：为保证每段查询可单独运行，本节重复使用 RFM 基础计算逻辑。

WITH customer_value_base AS (
    SELECT
        c.customer_id,
        c.customer_name,
        r.region_name,
        COUNT(DISTINCT o.order_id) AS completed_orders,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)) AS customer_sales,
        MAX(o.order_date) AS last_order_date
    FROM customers c
    JOIN regions r USING (region_id)
    JOIN orders o USING (customer_id)
    JOIN order_items oi USING (order_id)
    WHERE o.order_status = '已完成'
    GROUP BY
        c.customer_id,
        c.customer_name,
        r.region_name
),
analysis_date AS (
    SELECT
        MAX(order_date) AS analysis_date
    FROM orders
    WHERE order_status = '已完成'
),
customer_value_summary AS (
    SELECT
        cvb.customer_id,
        cvb.customer_name,
        cvb.region_name,
        cvb.completed_orders,
        cvb.customer_sales,
        cvb.last_order_date,
        DATEDIFF(ad.analysis_date, cvb.last_order_date) AS recency_days
    FROM customer_value_base cvb
    CROSS JOIN analysis_date ad
),
customer_rfm_scores AS (
    SELECT
        customer_id,
        customer_name,
        region_name,
        completed_orders,
        customer_sales,
        last_order_date,
        recency_days,
        NTILE(4) OVER (
            ORDER BY recency_days DESC, customer_id
        ) AS r_score,
        NTILE(4) OVER (
            ORDER BY completed_orders, customer_id
        ) AS f_score,
        NTILE(4) OVER (
            ORDER BY customer_sales, customer_id
        ) AS m_score
    FROM customer_value_summary
),
customer_rfm_total AS (
    SELECT
        customer_id,
        customer_name,
        region_name,
        completed_orders,
        customer_sales,
        last_order_date,
        recency_days,
        r_score,
        f_score,
        m_score,
        r_score + f_score + m_score AS rfm_total_score
    FROM customer_rfm_scores
),
segmented_customers AS (
    SELECT
        customer_id,
        customer_name,
        region_name,
        completed_orders,
        customer_sales,
        rfm_total_score,
        NTILE(4) OVER (
            ORDER BY
                rfm_total_score DESC,
                customer_sales DESC,
                customer_id
        ) AS value_tier
    FROM customer_rfm_total
),
segment_aggregated AS (
    SELECT
        value_tier,
        CASE
            WHEN value_tier = 1 THEN '高价值客户'
            WHEN value_tier = 2 THEN '中高价值客户'
            WHEN value_tier = 3 THEN '中价值客户'
            ELSE '低价值客户'
        END AS customer_segment,
        COUNT(*) AS segment_customers,
        SUM(customer_sales) AS segment_sales,
        AVG(customer_sales) AS avg_customer_sales,
        AVG(completed_orders) AS avg_completed_orders
    FROM segmented_customers
    GROUP BY value_tier
)
SELECT
    customer_segment,
    segment_customers,
    ROUND(
        segment_customers / NULLIF(SUM(segment_customers) OVER (), 0) * 100,
        2
    ) AS customer_share,
    ROUND(segment_sales, 2) AS segment_sales,
    ROUND(
        segment_sales / NULLIF(SUM(segment_sales) OVER (), 0) * 100,
        2
    ) AS sales_share,
    ROUND(avg_customer_sales, 2) AS avg_customer_sales,
    ROUND(avg_completed_orders, 2) AS avg_completed_orders
FROM segment_aggregated
ORDER BY value_tier;


-- ============================================================
-- Appendix A. Customer Repurchase Summary
-- 附录 A：客户复购概览
-- ============================================================
-- 本查询保留为 SQL 能力展示，不作为核心业务结论。
-- 当前模拟数据中复购客户占比异常偏高，因此解释时需注明数据局限。

WITH customer_order_summary AS (
    SELECT
        c.customer_id,
        COUNT(DISTINCT o.order_id) AS completed_orders,
        SUM(oi.quantity * oi.unit_price * (1 - oi.discount_rate)) AS customer_sales
    FROM customers c
    JOIN orders o USING (customer_id)
    JOIN order_items oi USING (order_id)
    WHERE o.order_status = '已完成'
    GROUP BY c.customer_id
),
customer_type_summary AS (
    SELECT
        customer_id,
        completed_orders,
        customer_sales,
        CASE
            WHEN completed_orders = 1 THEN 'one_time'
            WHEN completed_orders >= 2 THEN 'repeat'
        END AS customer_type
    FROM customer_order_summary
),
repurchase_summary AS (
    SELECT
        COUNT(*) AS total_customers,
        SUM(CASE WHEN customer_type = 'one_time' THEN 1 ELSE 0 END) AS one_time_customers,
        SUM(CASE WHEN customer_type = 'repeat' THEN 1 ELSE 0 END) AS repeat_customers,
        SUM(CASE WHEN customer_type = 'one_time' THEN customer_sales ELSE 0 END) AS one_time_customer_sales,
        SUM(CASE WHEN customer_type = 'repeat' THEN customer_sales ELSE 0 END) AS repeat_customer_sales
    FROM customer_type_summary
)
SELECT
    total_customers,
    one_time_customers,
    repeat_customers,
    ROUND(
        repeat_customers / NULLIF(total_customers, 0) * 100,
        2
    ) AS repurchase_rate,
    ROUND(one_time_customer_sales, 2) AS one_time_customer_sales,
    ROUND(repeat_customer_sales, 2) AS repeat_customer_sales,
    ROUND(
        repeat_customer_sales
        / NULLIF(one_time_customer_sales + repeat_customer_sales, 0) * 100,
        2
    ) AS repeat_sales_share
FROM repurchase_summary;

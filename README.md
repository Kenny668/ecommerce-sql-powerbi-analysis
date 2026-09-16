# 电商经营分析、客户价值分层与 MySQL 性能扩展

> 使用 MySQL 与 Power BI 分析 2024—2025 年模拟电商数据，完成经营分析、RFM 客户价值分层和三页可视化看板；进一步将订单明细扩展到约 500 万条，使用 Benchmark、EXPLAIN、索引和预聚合分析查询性能。

[查看业务分析 SQL](sql/02_analysis_queries.sql) · [查看规模化性能扩展](performance_extension/README.md) · [下载 Power BI 看板](ecommerce_business_analysis.pbix) · [下载业务分析作品集 PDF](output/pdf/电商经营分析_项目作品集.pdf)

项目分为两个相互衔接的阶段：

1. 业务分析阶段：基于原始模拟数据完成经营指标、趋势、品类、商品、地区和 RFM 分析，并制作 Power BI 看板。
2. 性能扩展阶段：在独立测试数据库中将订单明细扩展到约 10 万、100 万和 500 万条，观察相同 SQL 在不同规模下的性能变化，并实践基础优化方法。

## 项目概览

| 项目 | 内容 |
|---|---|
| 业务分析数据 | 500 名客户、4,714 笔订单、7,867 条订单明细 |
| 性能实验数据 | 约 10 万、100 万、500 万条订单明细 |
| 分析工具 | MySQL、MySQL Workbench、Power BI Desktop |
| 分析内容 | 经营指标、月度趋势、品类与商品、地区表现、RFM 客户分层、查询性能 |
| SQL 方法 | 多表连接、条件聚合、CTE、窗口函数、Benchmark、EXPLAIN、索引与预聚合 |
| 项目成果 | 6 个核心业务分析模块、3 页 Power BI 看板、1 个规模化性能扩展模块 |

统一销售额口径：

```text
销售额 = quantity × unit_price × (1 - discount_rate)
```

除订单状态概览外，销售额相关指标仅统计 `order_status = '已完成'` 的订单。

## 核心指标

| 已完成销售额 | 已完成订单数 | 客单价 | 订单完成率 |
|---:|---:|---:|---:|
| ¥1,697.09 万 | 4,058 | ¥4,182.07 | 86.08% |

总订单数为 4,714 笔，其中取消 372 笔、退款 284 笔，取消与退款订单合计占 13.92%。

## Power BI 看板

### 1. 经营概览与月度趋势

展示订单、客户、销售额、客单价和订单状态等核心指标，并观察月度销售额与环比变化。

![经营概览与月度趋势](powerbi/screenshots/01_business_overview.png)

### 2. 品类、商品与地区表现

比较品类销售额、商品销售额 Top 10 和不同地区的销售表现。

![品类、商品与地区表现](powerbi/screenshots/02_category_product_region.png)

### 3. RFM 客户价值分层

根据最近消费间隔、完成订单数和累计销售额对客户评分，并展示各客户层级的销售贡献和主要特征。

![RFM 客户价值分层](powerbi/screenshots/03_customer_rfm.png)

## MySQL 规模化性能扩展

业务分析完成后，进一步在独立的 `ecommerce_scale_test` 数据库中扩展模拟数据，测试两类查询：

- 按 `order_id` 从大量订单明细中定位 2 条记录的点查询。
- 关联订单与明细并计算 24 个月已完成销售额的分析型查询。

测试环境为 Windows、MySQL 8.0 和 MySQL Workbench。每组查询先预热 1 次，再正式执行 3 次，并使用正式结果的中位数进行比较。

| 订单明细规模 | 无索引点查询 | 有索引点查询 | 月度汇总无索引 | 月度汇总有索引 |
|---|---:|---:|---:|---:|
| 102,271 | 0.016 s | 0.000 s* | 0.109 s | 0.157 s |
| 999,109 | 0.141 s | 0.000 s* | 1.125 s | 2.282 s |
| 5,003,412 | 1.515 s | 0.000 s* | 8.688 s | 21.265 s |

\* `0.000 s` 是 Workbench 显示值，表示耗时低于当前显示精度，不代表实际耗时为零。

主要发现：

- 无索引点查询随数据规模扩大，从 `0.016 s` 增加到 `1.515 s`。
- 创建 `order_id` 二级索引后，点查询的访问类型由 `ALL` 变为 `ref`；500 万级时，`EXPLAIN rows` 从约 539 万降至 2。
- 月度汇总查询创建同一索引后，MySQL 改变了 JOIN 顺序并使用该索引，但整体耗时没有下降。索引被使用不能单独证明整条 SQL 已得到优化。
- 对频繁重复计算的月度指标，进一步创建 24 行月度汇总表，并模拟只重新计算和更新受影响月份。

完整脚本、执行计划、原始耗时和复现步骤见[规模化性能扩展模块](performance_extension/README.md)。

## 分析问题

本项目主要回答以下问题：

1. 整体订单规模、销售额、客单价及订单状态表现如何？
2. 月度销售额是否存在明显波动和阶段性高峰？
3. 哪些品类和商品贡献了主要销售收入？
4. 不同地区的销售规模、客单价和销售贡献有何差异？
5. 如何根据客户最近消费、购买频率和消费金额进行价值分层？
6. 数据扩大到数百万条后，相同 SQL 的性能如何变化？
7. 索引、预聚合和受影响范围更新分别解决什么问题？

## 主要业务发现

### 1. 月度销售存在阶段性高峰

连续两年的 6 月和 11 月均出现销售额上升。2025 年 11 月销售额约为 152.90 万元，为样本期最高水平，环比增长 177.01%。由于目前只有两年数据，该现象仅作为阶段性高峰描述，不能直接认定为稳定季节性。

### 2. 收入主要集中在三个核心品类

电脑办公、手机数码和家用电器的销售额占比分别为 35.09%、25.60% 和 20.41%，合计约 81.1%，是主要收入来源。食品饮料订单数和销量并不低，但销售额占比仅为 0.92%，主要受到商品单价差异影响。

### 3. 核心商品的收入驱动方式不同

电脑办公商品 05 销售额约为 140.30 万元，销售额排名第 1、销量排名第 5。电脑办公商品 06 和 07 的销售额分别排名第 2 和第 3，但销量排名仅为第 57 和第 45，说明其收入优势主要来自较高成交单价。

### 4. 地区销售规模与客单价需要结合判断

华东和华南合计贡献 46.22% 的已完成销售额。西南和华北均完成 486 笔订单，但西南客单价为 4,518.76 元，高于华北的 4,271.12 元，因此销售额也更高。

### 5. 高价值客户贡献较高

高价值客户占客户总数的 25%，贡献 41.03% 的销售额，人均销售额约 5.57 万元，平均完成订单数为 11.15 单。低价值客户贡献 10.32% 的销售额，人均销售额约 1.40 万元，平均完成订单数为 5.28 单。

> 本项目使用 `NTILE(4)` 进行相对价值分层，因此四个客户层级均为 125 人。这是分位数划分结果，并非自然形成的客户结构。

## SQL 实现

完整查询见 [`sql/02_analysis_queries.sql`](sql/02_analysis_queries.sql)，包括：

1. 经营概览
2. 月度销售表现、环比与累计销售额
3. 品类销售表现与销售占比
4. 商品销售额 Top 10、销量排名与平均成交单价
5. 地区销售表现、客单价与销售占比
6. RFM 客户明细及分层汇总
7. 客户复购概览（附录）

主要使用的 SQL 方法：

- `JOIN`、`LEFT JOIN`、`CROSS JOIN` 完成多表关联。
- `CASE WHEN` 统一订单状态口径。
- `WITH ... AS` 拆分多阶段计算。
- `LAG()` 计算月环比，`SUM() OVER()` 计算累计销售额。
- `RANK()` 完成品类、商品与地区排名。
- `NTILE()` 完成 RFM 评分和客户层级划分。
- `NULLIF()` 与 `ROUND()` 处理除零和结果展示。

<details>
<summary>查看 SQL 查询结果截图</summary>

### 经营概览

![SQL 经营概览](assets/sql-results/01_business_overview.png)

### 月度销售

![SQL 月度销售](assets/sql-results/02_monthly_sales_performance.png)

### 品类表现

![SQL 品类表现](assets/sql-results/03_category_sales_performance.png)

### 商品 Top 10

![SQL 商品表现](assets/sql-results/04_product_sales_performance.png)

### 地区表现

![SQL 地区表现](assets/sql-results/05_regional_sales_performance.png)

### RFM 分层汇总

![SQL RFM 分层汇总](assets/sql-results/06_2_customer_segment_summary.png)

</details>

## 数据表

| 表名 | 主要内容 |
|---|---|
| `regions` | 地区信息 |
| `customers` | 客户信息与所属地区 |
| `categories` | 商品品类 |
| `products` | 商品信息与标价 |
| `orders` | 订单日期、渠道和状态 |
| `order_items` | 商品、数量、成交单价和折扣 |
| `payments` | 支付方式、金额和日期 |

## 运行方式

环境要求：MySQL 8.0+，文件编码为 UTF-8 / `utf8mb4`。

1. 在 MySQL Workbench 中运行 [`sql/01_database_schema.sql`](sql/01_database_schema.sql)，创建数据库和模拟数据。
2. 运行 [`sql/02_analysis_queries.sql`](sql/02_analysis_queries.sql) 中的各分析模块。
3. 使用 Power BI Desktop 打开 [`ecommerce_business_analysis.pbix`](ecommerce_business_analysis.pbix) 查看三页看板。
4. 如需复现性能实验，按照 [`performance_extension/README.md`](performance_extension/README.md) 的顺序运行独立测试脚本。

> 注意：`01_database_schema.sql` 开头包含 `DROP DATABASE IF EXISTS ecommerce_project`，会删除同名数据库，请仅在测试环境执行。

## 项目结构

```text
ecommerce_sql_analysis_portfolio/
├── README.md
├── ecommerce_business_analysis.pbix
├── output/
│   └── pdf/
│       └── 电商经营分析_项目作品集.pdf
├── sql/
│   ├── 01_database_schema.sql
│   └── 02_analysis_queries.sql
├── powerbi/
│   └── screenshots/
│       ├── 01_business_overview.png
│       ├── 02_category_product_region.png
│       └── 03_customer_rfm.png
├── assets/
│   └── sql-results/
└── performance_extension/
    ├── README.md
    ├── sql/
    │   ├── 01_setup_scale_test.sql
    │   ├── 02_generate_100k_data.sql
    │   ├── 03_generate_1m_data.sql
    │   ├── 04_generate_5m_data.sql
    │   ├── 05_benchmark_explain.sql
    │   └── 06_preaggregation_incremental.sql
    └── results/
        ├── performance_results.md
        └── preaggregation_incremental.md
```

## 数据局限

1. 本项目使用模拟数据，分析结果主要用于展示 SQL 与 Power BI 分析方法，不代表真实电商行业水平。
2. 模拟数据复购率约为 99.80%，明显偏高，因此复购查询只作为 SQL 能力展示，不作为核心业务发现。
3. 部分订单日期早于客户注册日期，因此未开展注册转化、新老客户和客户生命周期分析。
4. 数据缺少采购成本、毛利率、库存、营销活动和售后原因等字段，因此不能直接判断盈利能力、库存风险或促销原因。
5. RFM 四个客户层级均为 25%，是 `NTILE(4)` 分位数划分结果。
6. 性能实验数据由原始样本重复扩展，数据分布较简单，不能等同于真实企业生产数据。
7. 性能测试运行于单机、单用户顺序执行环境，未覆盖并发查询、持续写入、自动调度和分布式处理。
8. 本项目在 500 万级已观察到明显性能变化，因此没有为了扩大数字继续进行可选的 1000 万级测试。

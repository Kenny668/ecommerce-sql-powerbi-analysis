# 电商项目规模化扩展：MySQL 性能分析与基础优化

本模块是[电商经营分析项目](../README.md)的性能扩展实验。原项目约有 7,867 条订单明细，本模块在独立测试数据库中将模拟数据扩展到约 10 万、100 万和 500 万条订单明细，使用 Benchmark 与 `EXPLAIN` 分析查询性能，并实践索引、预聚合和受影响月份更新。

本模块使用基于原样本重复扩展的模拟数据，目的是复现和解释性能变化，不将其描述为真实企业生产数据。

## 核心结果

| 订单明细规模 | 无索引点查询 | 有索引点查询 | 月度汇总无索引 | 月度汇总有索引 |
|---|---:|---:|---:|---:|
| 102,271 | 0.016 s | 0.000 s* | 0.109 s | 0.157 s |
| 999,109 | 0.141 s | 0.000 s* | 1.125 s | 2.282 s |
| 5,003,412 | 1.515 s | 0.000 s* | 8.688 s | 21.265 s |

\* `0.000 s` 是 MySQL Workbench 的显示值，表示耗时低于当前显示精度，不代表实际耗时为零。

实验得到三个主要发现：

- 数据规模扩大后，无索引点查询和大范围月度汇总的耗时明显增加。
- `order_id` 二级索引将点查询的访问方式从 `ALL` 改为 `ref`；500 万级时，`EXPLAIN rows` 从约 539 万降至 2。
- 同一索引用于月度销售额查询时虽然被 MySQL 使用，但整体耗时没有下降。因此，判断优化效果需要结合 `EXPLAIN` 和实际 Benchmark。

对于频繁重复计算的月度指标，本模块进一步创建只含 24 行的月度汇总表，并模拟只重新计算和更新受影响月份，理解预聚合与基础增量处理如何减少重复历史计算。

详细实验记录：

- [性能测试与 EXPLAIN 结果](results/performance_results.md)
- [预聚合与基础增量更新实验](results/preaggregation_incremental.md)

## 目录结构

```text
performance_extension/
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

## 文件说明

| 文件 | 作用 |
|---|---|
| [01_setup_scale_test.sql](sql/01_setup_scale_test.sql) | 创建独立测试数据库并重建测试表；`order_items_scale.order_id` 初始不建索引 |
| [02_generate_100k_data.sql](sql/02_generate_100k_data.sql) | 生成约 10 万条订单明细并检查数据完整性 |
| [03_generate_1m_data.sql](sql/03_generate_1m_data.sql) | 生成约 100 万条订单明细并检查数据完整性 |
| [04_generate_5m_data.sql](sql/04_generate_5m_data.sql) | 生成约 500 万条订单明细并检查数据完整性 |
| [05_benchmark_explain.sql](sql/05_benchmark_explain.sql) | 复现点查询、月度汇总及索引前后的 Benchmark 与 `EXPLAIN` |
| [06_preaggregation_incremental.sql](sql/06_preaggregation_incremental.sql) | 创建月度汇总表，并模拟重算、更新受影响月份 |

## 测试方法

- 环境：Windows、MySQL 8.0、MySQL Workbench。
- 数据库：使用独立的 `ecommerce_scale_test`，不向原项目数据库写入扩展数据。
- 两类测试查询：按 `order_id` 精确查找明细；计算已完成订单的月度销售额。
- 每组查询先预热 1 次，再正式执行 3 次，以正式结果的中位数作为基准时间。
- 使用 `EXPLAIN` 对比 `type`、`possible_keys`、`key`、`rows` 和 JOIN 访问顺序。

## 复现步骤

运行前需要在 MySQL 中准备原项目的 `ecommerce_project.orders` 与 `ecommerce_project.order_items`。生成脚本的批次和 ID 偏移规则基于本项目原样本设计。

1. 执行 [01_setup_scale_test.sql](sql/01_setup_scale_test.sql)，创建干净的测试表。
2. 根据需要只选择一个数据生成脚本：
   - 约 10 万级：[02_generate_100k_data.sql](sql/02_generate_100k_data.sql)
   - 约 100 万级：[03_generate_1m_data.sql](sql/03_generate_1m_data.sql)
   - 约 500 万级：[04_generate_5m_data.sql](sql/04_generate_5m_data.sql)
3. 执行 [05_benchmark_explain.sql](sql/05_benchmark_explain.sql)，按脚本分区记录无索引与有索引结果。
4. 测试下一个规模前，重新执行第 1 步恢复初始状态，再选择下一个生成脚本。
5. 在 500 万级测试数据上执行 [06_preaggregation_incremental.sql](sql/06_preaggregation_incremental.sql)，复现月度预聚合和受影响月份更新。

三个生成脚本是不同规模的完整生成方案，不应在同一批数据上依次追加执行。`01_setup_scale_test.sql` 和预聚合脚本中的重建操作会删除相应测试表的已有数据。

## 技术范围与限制

本模块涉及：

- MySQL 递归 CTE 与批次数据生成
- Benchmark 与中位数记录
- `EXPLAIN` 执行计划
- 主键索引与二级索引
- `ALL`、`ref`、`eq_ref`
- JOIN 顺序变化
- 月度预聚合表
- 标量子查询更新受影响月份

实验运行于单机、单用户顺序执行环境，未覆盖并发访问、持续写入、自动变更识别、任务调度、失败重试和分布式数据平台。1000 万级在原计划中属于可选阶段，本次在 500 万级已经观察到明显性能变化，因此没有为了扩大数字继续生成数据。

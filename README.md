# Retailrocket 转化分析

用 Retail Rocket 匿名电商行为数据，描述浏览、加购、下单的转化，并比较一级类目和商品在售状态。分析结论、图表和指标口径在 [analysis-report.md](analysis-report.md)。

## 数据来源

[Retailrocket ecommerce dataset](https://www.kaggle.com/datasets/retailrocket/ecommerce-dataset)。原始 CSV 不要放进公开仓库，下载后按下面的文件名使用。

| 文件 | 导入后的表 | 内容 |
| --- | --- | --- |
| `events.csv` | `events` | 浏览、加购、下单行为 |
| `item_properties_part1.csv`、`item_properties_part2.csv` | `item_properties` | 商品属性的历史快照 |
| `category_tree.csv` | `category_tree` | 类目的父子关系 |

`events` 的 `timestamp` 是 UTC 毫秒时间戳。`event` 取值为 `view`、`addtocart`、`transaction`。`transactionid` 只在下单时有值，空字符串在导入时转成 `NULL`。一个订单可以对应多行商品，统计订单时按 `transactionid` 去重。

`item_properties` 里会解释的属性只有 `categoryid` 和 `available`（1 为在售，0 为下架）。其余数字属性是哈希值，查询不使用。类目和在售状态都按行为发生时已经生效的快照匹配，不用商品最新的一条属性。`category_tree.parentid` 为空表示一级类目。

## 仓库文件

- `import_data.sql`：建库、导入、索引
- `01_module1_overall_funnel.sql`：整体漏斗和用户分层
- `02_module2_category_conversion.sql`：一级类目
- `03_module3_available_conversion.sql`：在售状态
- `04_module4_user_time_series.sql`：小时、星期和下单前路径
- `visualize/`：四张结果图的作图脚本
- `results/`：查询导出和 `1.png` 到 `4.png`
- [analysis-report.md](analysis-report.md)：结果和结论

`import_data.sql` 从 `D:/MySQL/MySQL Server 8.0/Uploads/` 读取 CSV。MySQL 只允许从该目录 `LOAD DATA`，而且文件较大，适合在 mysql 命令行执行，不适合在 Workbench 里用默认超时跑。导入前把四份 CSV 放到这个 Uploads 目录。

导入后的索引：`events(visitorid, timestamp)` 用于按用户取时间序列；`item_properties(itemid)` 用于按商品匹配快照。没有另建 `(itemid, timestamp)`。

作图脚本在 `visualize/` 下，读 `results/` 里的导出，并把图写回 `results/`。

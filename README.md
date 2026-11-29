---README.md ---项目迭代中，持续更新...

# 在线零售数据集 ETL 清洗与数仓分层 Demo

基于 MySQL 实现的在线零售订单 ETL 练习项目，完整走通 ODS → DWD → DWS → ADS 分层链路。项目遵循“先探查、后定规则、再开发 ETL、最后校验”的真实数据开发流程，适合作为数据开发 / ETL 工程师的简历项目。

当前状态：SQL 代码部分已完成（探查、ODS、DWD、DWS、校验、ADS 报表查询）；BI 看板待做，计划先用帆软 BI、再用 Power BI 按同一口径复刻，截图后续补入 `screenshots/`。

## 数据集与工具

- 数据集：UCI Online Retail，https://archive.ics.uci.edu/dataset/352/online+retail
- 数据库：MySQL 8.0.34，库名 `etl_project`
- 工具：DBeaver 26.2.3 + VS Code 1.143.1
- 原始 CSV 下载后放本地 `raw_data/` 再导入 ODS；该目录已在 `.gitignore` 中忽略，仓库不存放原始数据文件

## 项目目录说明

- `explore/`：前置数据质量探查 SQL，用于扫描原始数据异常并确定清洗口径
- `ods/`：ODS 层建表脚本，原始数据原样落地（全字符串，不做类型转换）
- `dwd/`：DWD 业务表与 `bad_data` 脏数据表建表脚本，以及 ODS → DWD 清洗分流主脚本
- `dws/`：DWS 主题汇总层建表与 DWD → DWS 汇总脚本
- `ads/`：ADS 应用报表查询，为业务分析和 BI 提供报表数据
- `verify/`：一致性与守恒校验脚本（ODS → DWD 分流守恒、DWS 维度对账）
- `doc/`：业务口径说明
- `screenshots/`：运行截图，按 `explore`、`ODS`、`DWD`、`DWS` 分文件夹存放；BI 截图后续补入

## 执行顺序

1. 数据探查：运行 `explore/01_data_quality_explore.sql`，确认清洗规则
2. 建 ODS 层：运行 `ods/01_create_ods_table.sql`，建库建表后导入原始 CSV
3. 建 DWD 层：运行 `dwd/02_create_bad_dwd_table.sql`，创建 DWD 业务表与 `bad_data` 脏数据表
4. ODS → DWD 清洗：运行 `dwd/03_ods_to_bad_dwd_etl.sql`，完成类型转换、业务标记与脏数据分流，采用临时表 + `RENAME` 原子切换
5. 分流校验：运行 `verify/verify01_consistency_check.sql`，核对 ODS 总行数 = DWD 有效行数 + 脏数据行数
6. 建 DWS 层：运行 `dws/04_create_dws_tables.sql`，创建 4 张主题汇总表（见下）
7. DWD → DWS 汇总：运行 `dws/05_dwd_to_dws_etl.sql`，按主题粒度汇总写入 DWS
8. DWS 校验：运行 `verify/06_validate_dws.sql`，做整体与维度级对账，差异检查应返回 0 行
9. ADS 报表：运行 `ads/07_ads_monthly_report.sql`，产出 7 类报表查询，供 BI 直接取数

## DWS 主题表

| 表名 | 粒度 | 用途 |
| :--- | :--- | :--- |
| `dws_sales_day` | 一天一行 | 每日销售/退货金额、净销售额、订单数、客户数 |
| `dws_customer_sales` | 一个登记客户一行 | 客户消费金额、订单数、首末交易时间（不含匿名客户） |
| `dws_product_sales` | 一个商品编码一行 | 商品销售/退货数量与金额、订单数 |
| `dws_country_sales` | 一个国家一行 | 国家销售规模、客户数、正常销售客单价 |

统一口径：`net_amount = sales_amount - return_amount`；退货金额与退货数量取绝对值汇总；正常销售客单价 = 正常销售金额 / 正常销售订单数（订单数为 0 时为 0）。

## ADS 报表（07）

1. 月度销售汇总（由日表汇总金额与数量）
2. 月度订单与客户统计（回 DWD 重新 `COUNT(DISTINCT)`，避免日去重数直接相加重复计算）
3. 国家销售排行榜
4. 商品销售排行榜 Top 20
5. 客户消费排行榜 Top 20（仅登记客户）
6. 每日销售趋势
7. 每日客户数量趋势（每日去重数，不可相加当月度去重数）

## 清洗口径（来自探查，详见 `doc/business_case.md`）

| 场景 | 处理 | 流向 |
| :--- | :--- | :--- |
| `quantity = 0` | 无商品流转，判定脏数据 | `bad_data` |
| `quantity < 0` 或订单号以 `C` 开头 | 标记退货，有效业务数据 | DWD |
| `unitprice = 0` 且 `quantity > 0` | 样品赠送，有效数据 | DWD |
| `customerid` 为空 | 匿名客户，不判定脏数据 | DWD 保留 |
| `unitprice < 0` | 单价异常，判定脏数据 | `bad_data` |
| 日期/数量/单价格式异常 | 格式脏数据，记录 `dirty_reason` | `bad_data` |

## 技术要点

- 先探查后开发：所有清洗规则来自 `explore/` 探查结果，截图留痕
- 原子切换：临时表中转 + `RENAME TABLE` 替换正式表，保证切换过程可用
- 脏数据溯源：脏数据单独落表并记录 `dirty_reason`，方便复盘
- 数据守恒与对账：ODS → DWD 行数守恒；DWS 与 DWD 做整体及日/客户/商品/国家维度对账，并校验净销售额与客单价公式
- 去重粒度意识：日订单数、客户数不可直接累加为月度/全局去重数，月度指标回 DWD 重算

## BI 计划（待做）

- 先用帆软 BI 连接 MySQL `etl_project`，以 DWS 四表 + ADS 七段查询为数据集，做销售总览、国家排行、商品 Top、客户 Top 看板
- 再用 Power BI 按同一指标口径复刻一遍，截图补入 `screenshots/` 后更新本节

## 项目说明

- 项目性质：个人练习项目，用于练习 MySQL ETL 分层开发、数据质量探查与脏数据治理
- Demo 备份策略：固定后缀 `_old` 备份、运行前清理旧备份以便重复执行；生产环境一般由外层调度拼接时间后缀做多版本快照，本项目不做生产级调度
- 使用工具：DBeaver 26.2.3 + MySQL 8.0.34 + VS Code 1.143.1
- 数据集来源：https://archive.ics.uci.edu/dataset/352/online+retail


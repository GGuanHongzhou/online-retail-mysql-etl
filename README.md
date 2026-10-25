---README.md ---项目迭代中，持续更新...

-零售数据集 ETL 清洗与数仓分层 Demo

-本项目为个人在线零售数据集 ETL 清洗 Demo，基于 MySQL 实现 ODS 层到 DWD 层的数据清洗与脏数据分流。项目遵循“先探查、后定规则、再开发 ETL”的真实数据开发流程，适合作为数据开发/ETL 工程师的简历项目。

项目目录说明
`raw_data/`：存放原始CSV数据源
`ods/`：ODS层建表脚本，负责原始数据落地
`dwd/`:DWD层、脏数据表建表脚本，以及主ETL清洗脚本(`03_ods_to_bad_dwd_etl.sql`)
`explore/`：前置数据质量探查SQL脚本，用于扫描原始数据异常，确定业务清洗口径
`verify/`：ETL跑完后的一致性校验脚本，核对数据分流行数守恒
`doc/`：业务口径说明、文档资料
`screenshots/`：项目运行截图，内部按 `explore`、`ods`、`dwd` 分文件夹存放

执行顺序
1. 数据探查：运行 `explore/01_data_quality_explore.sql`，完成数据探查，确认清洗规则。
2. 建 ODS 层：运行 `ods/01_create_ods_table.sql`，创建 ODS 表并导入原始 CSV 数据。
3. 建 DWD 层：运行 `dwd/02_create_bad_dwd_table.sql`，创建 DWD 业务表与 `bad_data` 脏数据表。
4. 执行 ETL：运行 `dwd/03_ods_to_bad_dwd_etl.sql`，执行 ODS 到 DWD 的清洗分流，采用临时表 + `RENAME` 原子切换方案。
5. 一致性校验：运行 `verify/01_consistency_check.sql`，校验总条数、脏数据数、有效数据数之和是否守恒。

技术要点
-原子切换：使用临时表中转，`RENAME TABLE` 原子替换正式表，保证表切换过程可用性，适合 Demo 场景
-精细化分流：区分有效退货记录、赠品订单、匿名客户订单，边界规则全部来自原始数据探查结果
-脏数据溯源：脏数据单独落表，并记录 `dirty_reason` 脏数据原因，方便后续复盘溯源

项目说明
- 项目性质：练习项目，用于练习 MySQL ETL 分层开发、数据质量探查、脏数据治理。
- 使用工具：DBeaver 26.2.3 + MySQL 8.0.34 + VS Code 1.143.1
- 数据集来源：https://archive.ics.uci.edu/dataset/352/online+retail


-- ============================================================
-- 文件名称：04_create_dws_tables.sql
-- 所属层级：DWS 数据汇总层
-- 主要作用：创建四张 DWS 主题汇总表
--
-- 数据来源：dwd_online_retail
--
-- 四张表及其统计粒度：
-- 1. dws_sales_day       ：一天一行
-- 2. dws_customer_sales  ：一个登记客户一行
-- 3. dws_product_sales   ：一个商品编码一行
-- 4. dws_country_sales   ：一个国家一行
--
-- 执行注意：
-- DROP TABLE 会删除原表及原有数据。
-- 只在初始化或需要重建表结构时执行。
-- 日常更新 DWS 数据不需要重新执行本文件。
-- ============================================================

USE etl_project;

-- 1.删除旧表
-- 如果表不存在，IF EXISTS 可以避免报错。
-- 先删除旧表，再重新创建，保证表结构与本次设计一致。
DROP TABLE IF EXISTS dws_sales_day;

DROP TABLE IF EXISTS dws_customer_sales;

DROP TABLE IF EXISTS dws_product_sales;

DROP TABLE IF EXISTS dws_country_sales;

-- ============================================================
-- 2. 创建日销售主题表
--
-- 表名：dws_sales_day
-- 统计粒度：一天一行
--
-- 主要用途：
-- 分析每天的销售额、退货额、净销售额、订单数和客户数。
--
-- 主键：
-- stat_date
-- 因为每天只能有一条汇总记录。
-- ============================================================
CREATE TABLE dws_sales_day(
    stat_date DATE NOT NULL COMMENT '统计日期',
    total_orders BIGINT NOT NULL DEFAULT 0 COMMENT '全部订单数',
    sales_orders BIGINT NOT NULL DEFAULT 0 COMMENT '销售订单数',
    return_orders BIGINT NOT NULL DEFAULT 0 COMMENT '退货订单数',
    sales_quantity BIGINT NOT NULL DEFAULT 0 COMMENT '销售商品数量',
    return_quantity BIGINT NOT NULL DEFAULT 0 COMMENT '退货商品数量',
    sales_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '销售金额',
    return_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '退货金额',
    net_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '净销售额',
    customer_count BIGINT NOT NULL DEFAULT 0 COMMENT '登记客户数',
    PRIMARY KEY (stat_date)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='DWS日销售主题汇总表';

-- ============================================================
-- 3. 创建客户消费主题表
--
-- 表名：dws_customer_sales
-- 统计粒度：一个登记客户一行
--
-- 主要用途：
-- 分析每个客户的购买金额、退货金额、订单数、
-- 购买数量以及首次和最近交易时间。
--
-- 主键：
-- customerid
-- 一个客户 ID 只能有一条汇总记录。
--
-- 匿名客户不进入这张表。
-- ============================================================
CREATE TABLE dws_customer_sales(
    customerid VARCHAR(100) NOT NULL COMMENT '客户ID',
    sales_orders BIGINT NOT NULL DEFAULT 0 COMMENT '销售订单数',
    return_orders BIGINT NOT NULL DEFAULT 0 COMMENT '退货订单数',
    sales_quantity BIGINT NOT NULL DEFAULT 0 COMMENT '销售商品数量',
    return_quantity BIGINT NOT NULL DEFAULT 0 COMMENT '退货商品数量',
    sales_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '销售金额',
    return_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '退货金额',
    net_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '净销售额',
    first_order_date DATETIME NULL COMMENT '首次交易时间',
    last_order_date DATETIME NULL COMMENT '最近交易时间',
    PRIMARY KEY (customerid)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='DWS客户消费主题汇总表';

-- ============================================================
-- 4. 创建商品销售主题表
--
-- 表名：dws_product_sales
-- 统计粒度：一个商品编码一行
--
-- 主要用途：
-- 分析商品销售数量、退货数量、销售金额、
-- 退货金额以及订单数量。
--
-- 主键：
-- stockcode
-- 一个商品编码只能有一条汇总记录。
-- ============================================================
CREATE TABLE dws_product_sales(
    stockcode VARCHAR(100) NOT NULL COMMENT '商品编码',
    description VARCHAR(255) NULL COMMENT '商品名称',
    sales_quantity BIGINT NOT NULL DEFAULT 0 COMMENT '销售商品数量',
    return_quantity BIGINT NOT NULL DEFAULT 0 COMMENT '退货商品数量',
    sales_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '销售金额',
    return_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '退货金额',
    net_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '净销售额',
    sales_orders BIGINT NOT NULL DEFAULT 0 COMMENT '销售订单数',
    return_orders BIGINT NOT NULL DEFAULT 0 COMMENT '退货订单数',
    PRIMARY KEY (stockcode)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='DWS商品销售主题汇总表';

-- ============================================================
-- 5. 创建国家销售主题表
--
-- 表名：dws_country_sales
-- 统计粒度：一个国家或地区一行
--
-- 主要用途：
-- 比较不同国家的销售额、退货额、订单数、
-- 客户数和正常销售客单价。
--
-- 主键：
-- country
-- 一个国家只能有一条汇总记录。
-- ============================================================
CREATE TABLE dws_country_sales(
    country VARCHAR(100) NOT NULL COMMENT '国家或地区',
    sales_orders BIGINT NOT NULL DEFAULT 0 COMMENT '销售订单数',
    return_orders BIGINT NOT NULL DEFAULT 0 COMMENT '退货订单数',
    sales_quantity BIGINT NOT NULL DEFAULT 0 COMMENT '销售商品数量',
    return_quantity BIGINT NOT NULL DEFAULT 0 COMMENT '退货商品数量',
    sales_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '销售金额',
    return_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '退货金额',
    net_amount DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '净销售额',
    customer_count BIGINT NOT NULL DEFAULT 0 COMMENT '登记客户数',
    avg_order_value DECIMAL(18,3) NOT NULL DEFAULT 0 COMMENT '正常销售客单价',
    PRIMARY KEY (country)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='DWS国家销售主题汇总表';


-- 6.检查并查看字段
-- DESC 可以查看字段名称、类型、是否允许 NULL、主键等信息。
SHOW TABLES LIKE 'dws_%';

DESC dws_sales_day;

DESC dws_customer_sales;

DESC dws_product_sales;

DESC dws_country_sales
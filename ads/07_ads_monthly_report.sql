-- ============================================================
-- 文件名称：07_ads_monthly_report.sql
-- 所属层级：ADS 应用数据层
-- 主要作用：为业务分析和 BI 提供报表数据
--
-- 数据来源：
-- DWS 四张主题汇总表
-- DWD 明细表
--
-- 本文件包含：
-- 1. 月度销售汇总
-- 2. 月度订单与客户统计
-- 3. 国家销售排行榜
-- 4. 商品销售排行榜
-- 5. 客户消费排行榜
-- 6. 每日销售趋势
-- 7. 每日客户数量趋势
--
-- ============================================================

-- 1. 选择数据库
USE etl_project;

-- ============================================================
-- 第一部分：月度销售汇总报表
--
-- 数据来源：dws_sales_day
-- 统计粒度：一个月份一行
--
-- 主要指标：
-- 销售金额、退货金额、净销售额、
-- 销售数量、退货数量。
--
-- ADS 只需要将每日指标汇总为月度指标。
-- ============================================================

SELECT 
    DATE_FORMAT(stat_date,'%Y-%m') AS stat_month,
    SUM(sales_amount) AS sales_amount,
    SUM(return_amount) AS return_amount,
    SUM(net_amount) AS net_amount,
    SUM(sales_quantity) AS sales_quantity,
    SUM(return_quantity) AS return_quantity
FROM dws_sales_day
GROUP BY DATE_FORMAT(stat_date, '%Y-%m')
ORDER BY stat_month;

-- ============================================================
-- 第二部分：月度订单与客户统计报表
--
-- 数据来源：dwd_online_retail
-- 统计粒度：一个月份一行
--
-- 主要指标：
-- 全部订单数、销售订单数、退货订单数、客户数。
--
-- 为什么这里使用 DWD，而不是直接 SUM 日表？
--
-- 因为：
-- 1. 同一个订单可能出现在不同日期。
-- 2. 同一个客户可能在一个月内多天消费。
--
-- 如果直接累加日表中的去重订单数和客户数，
-- 可能会重复计算。
--
-- 所以月度去重指标需要重新 COUNT(DISTINCT)。
-- ============================================================

SELECT
    DATE_FORMAT(invoicedate,'%Y-%m') AS stat_month,
    COUNT(DISTINCT invoiceno) AS total_orders,
    COUNT(DISTINCT CASE 
        WHEN order_type = '正常销售' 
        THEN invoiceno
    END) AS sales_orders,
    COUNT(DISTINCT CASE 
        WHEN order_type = '退货' 
        THEN invoiceno
    END) AS return_orders,
    -- 月度登记客户数
    -- 同一个客户整个月只计算一次
    COUNT(DISTINCT CASE
        WHEN customer_tag = '登记客户'
         AND customerid IS NOT NULL
         AND TRIM(customerid) <> ''
        THEN customerid
    END) AS customer_count
FROM dwd_online_retail
GROUP BY DATE_FORMAT(invoicedate,'%Y-%m') 
ORDER BY stat_month ASC;

-- ============================================================
-- 第三部分：国家销售排行榜
--
-- 数据来源：dws_country_sales
-- 统计粒度：一个国家一行
--
-- 主要用途：
-- 比较不同国家的销售规模、退货规模和客户数量。
--
-- BI:国家销售排行榜、国家销售金额柱状图。
-- ============================================================

SELECT
    country,
    sales_orders,
    return_orders,
    sales_quantity,
    return_quantity,
    sales_amount,
    return_amount,
    net_amount,
    customer_count,
    avg_order_value
FROM dws_country_sales
ORDER BY net_amount DESC;

-- ============================================================
-- 第四部分：商品销售排行榜
--
-- 数据来源：dws_product_sales
-- 统计粒度：一个商品编码一行
--
-- 主要用途：
-- 找出销售表现较好的商品。
--
-- LIMIT 20：
-- 只展示净销售额最高的 20 个商品。
-- BI:商品销售排行榜、商品销售金额柱状图。
-- ============================================================

SELECT
    stockcode,
    description,
    sales_quantity,
    return_quantity,
    sales_amount,
    return_amount,
    net_amount,
    sales_orders,
    return_orders
FROM dws_product_sales
ORDER BY net_amount DESC
LIMIT 20;

-- ============================================================
-- 第五部分：客户消费排行榜
--
-- 数据来源：dws_customer_sales
-- 统计粒度：一个登记客户一行
--
-- 主要用途：
-- 找出消费金额较高的客户。
--
-- 这里只包含登记客户，不包含匿名客户。
--
-- BI:客户消费排行榜、客户价值分析。
-- ============================================================

SELECT
    customerid,
    sales_orders,
    return_orders,
    sales_quantity,
    return_quantity,
    sales_amount,
    return_amount,
    net_amount,
    first_order_date,
    last_order_date
FROM dws_customer_sales
ORDER BY net_amount DESC
LIMIT 20;

-- ============================================================
-- 第六部分：每日销售趋势
--
-- 数据来源：dws_sales_day
-- 统计粒度：一天一行
--
-- 主要用途：
-- 观察每天销售金额、退货金额和净销售额的变化。
--
-- BI:每日销售趋势折线图。
-- ============================================================

SELECT
    stat_date,
    sales_amount,
    return_amount,
    net_amount,
    sales_quantity,
    return_quantity
FROM dws_sales_day
ORDER BY stat_date;


-- ============================================================
-- 第七部分：每日客户数量趋势
--
-- 数据来源：dws_sales_day
-- 统计粒度：一天一行
--
-- 主要用途：
-- 观察每天有多少登记客户发生交易。
--
-- 注意：
-- 这里是每日去重客户数。
-- 不可以直接把每天的客户数相加，
-- 当作整个月的去重客户数。
--
-- 月度去重客户数应使用第二部分的 DWD 查询。
--
-- BI:每日客户数量趋势折线图。
-- ============================================================

SELECT
    stat_date,
    customer_count
FROM dws_sales_day
ORDER BY stat_date;

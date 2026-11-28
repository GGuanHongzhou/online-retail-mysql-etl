-- ============================================================
-- 文件名称：06_validate_dws.sql
-- 所属层级：DWS 数据质量检查
-- 主要作用：检查 DWS 汇总数据是否准确
--
-- 检查内容：
-- 1. 四张 DWS 表的数据量
-- 2. DWD 与 DWS 整体金额、数量对账
-- 3. 全局订单数检查
-- 4. 日销售主题维度对账
-- 5. 客户消费主题维度对账
-- 6. 商品销售主题维度对账
-- 7. 国家销售主题维度对账
-- 8. 净销售额检查
-- 9. 国家客单价检查
-- 10. 查看各主题表数据
--
-- 正常情况下：
-- 各维度差异检查应返回 0 行。
-- ============================================================


USE etl_project;


-- ============================================================
-- 
-- 第一部分：检查四张 DWS 表的数据量
--
-- ============================================================

SELECT 'dws_sales_day' AS table_name,
       COUNT(*) AS row_count
FROM dws_sales_day
UNION ALL
SELECT 'dws_customer_sales',
       COUNT(*)
FROM dws_customer_sales
UNION ALL
SELECT 'dws_product_sales',
       COUNT(*)
FROM dws_product_sales
UNION ALL
SELECT 'dws_country_sales',
       COUNT(*)
FROM dws_country_sales;

-- ============================================================
-- 第二部分：DWD 与 DWS 整体金额、数量对账
--
-- DWD：
-- 从明细层重新计算销售金额、退货金额和数量。
--
-- DWS：
-- 从日销售主题表汇总相同指标。
--
-- 如果两层计算口径一致：
-- 两行数据中的金额和数量应该一致。
--
-- 注意：
-- 这里不比较订单数和客户数，因为它们有去重粒度问题。
-- ============================================================

SELECT 
    'DWD' AS data_layer,
    SUM(CASE
        WHEN order_type = '正常销售'
        THEN quantity * unitprice
        ELSE 0
    END) AS sales_amount,
    SUM(CASE
        WHEN order_type = '退货'
        THEN ABS(quantity * unitprice)
        ELSE 0
    END) AS return_amount,
    SUM(CASE
        WHEN order_type = '正常销售'
        THEN quantity
        ELSE 0
    END) AS sales_quantity,
    SUM(CASE
        WHEN order_type = '退货'
        THEN ABS(quantity)
        ELSE 0
    END) AS return_quantity
FROM dwd_online_retail
UNION ALL
SELECT
    'DWS',

    SUM(sales_amount),

    SUM(return_amount),

    SUM(sales_quantity),

    SUM(return_quantity)
FROM dws_sales_day;

-- ============================================================
-- 第三部分：检查全局订单数
--
-- 第一条：
-- DWD 全部订单编号去重。
--
-- 第二条：
-- 将 DWS 每天的订单数相加。
--
-- 注意：
-- 两个结果不一定相等。
--
-- 原因：
-- 如果同一个订单号出现在不同日期，
-- 日表会在不同日期分别计数。
--
-- 所以：
-- 月度或全局订单数必须回到 DWD 重新 COUNT(DISTINCT)。
-- ============================================================

SELECT
    COUNT(DISTINCT invoiceno) AS dwd_total_orders
FROM dwd_online_retail;
SELECT
    SUM(total_orders) AS dws_daily_total_orders
FROM dws_sales_day;

-- ============================================================
-- 第四部分：日销售主题维度级对账
--
-- 对账粒度：stat_date
--
-- 先从 DWD 按日期重新汇总，
-- 再与 DWS 日销售表进行比较。
--
-- 正常情况下返回 0 行。
-- ============================================================

SELECT 
    d.stat_date,

    d.sales_amount AS dwd_sales_amount,
    s.sales_amount AS dws_sales_amount,

    d.return_amount AS dwd_return_amount,
    s.return_amount AS dws_return_amount,

    d.sales_quantity AS dwd_sales_quantity,
    s.sales_quantity AS dws_sales_quantity,

    d.return_quantity AS dwd_return_quantity,
    s.return_quantity AS dws_return_quantity,

    d.total_orders AS dwd_total_orders,
    s.total_orders AS dws_total_orders

FROM (
    SELECT 
        DATE(invoicedate) AS stat_date,
        SUM(CASE
            WHEN order_type = '正常销售'
            THEN quantity * unitprice
            ELSE 0
        END) AS sales_amount,
        SUM(CASE
            WHEN order_type = '退货'
            THEN ABS(quantity * unitprice)
            ELSE 0
        END) AS return_amount,
        SUM(CASE
            WHEN order_type = '正常销售'
            THEN quantity
            ELSE 0
        END) AS sales_quantity,
        SUM(CASE
            WHEN order_type = '退货'
            THEN ABS(quantity)
            ELSE 0
        END) AS return_quantity,
        COUNT(DISTINCT invoiceno) AS total_orders
    FROM dwd_online_retail
    GROUP BY DATE(invoicedate)
) d
LEFT JOIN dws_sales_day s ON d.stat_date = s.stat_date
WHERE s.stat_date IS NULL
   OR ABS(d.sales_amount - s.sales_amount) > 0.001
   OR ABS(d.return_amount - s.return_amount) > 0.001
   OR d.sales_quantity <> s.sales_quantity
   OR d.return_quantity <> s.return_quantity
   OR d.total_orders <> s.total_orders;
-- 反向检查
SELECT
    s.stat_date
FROM dws_sales_day s
LEFT JOIN (
    SELECT DISTINCT
        DATE(invoicedate) AS stat_date
    FROM dwd_online_retail
) d
    ON s.stat_date = d.stat_date
WHERE d.stat_date IS NULL;

-- ============================================================
-- 第五部分：客户消费主题维度级对账
--
-- 对账粒度：customerid
--
-- 只比较登记客户。
-- 匿名客户不属于客户消费主题的统计范围。
--
-- 对比：
-- 销售金额、退货金额、销售数量、退货数量、
-- 销售订单数、退货订单数。
--
-- 正常情况下返回 0 行。
-- ============================================================

SELECT 
    d.customerid,

    d.sales_amount AS dwd_sales_amount,
    s.sales_amount AS dws_sales_amount,

    d.return_amount AS dwd_return_amount,
    s.return_amount AS dws_return_amount,

    d.sales_quantity AS dwd_sales_quantity,
    s.sales_quantity AS dws_sales_quantity,

    d.return_quantity AS dwd_return_quantity,
    s.return_quantity AS dws_return_quantity,

    d.sales_orders AS dwd_sales_orders,
    s.sales_orders AS dws_sales_orders,

    d.return_orders AS dwd_return_orders,
    s.return_orders AS dws_return_orders
FROM (
    SELECT 
        customerid,
        SUM(CASE
            WHEN order_type = '正常销售'
            THEN quantity * unitprice
            ELSE 0
        END) AS sales_amount,
        SUM(CASE
            WHEN order_type = '退货'
            THEN ABS(quantity * unitprice)
            ELSE 0
        END) AS return_amount,
        SUM(CASE
            WHEN order_type = '正常销售'
            THEN quantity
            ELSE 0
        END) AS sales_quantity,
        SUM(CASE
            WHEN order_type = '退货'
            THEN ABS(quantity)
            ELSE 0
        END) AS return_quantity,
        COUNT(DISTINCT CASE
            WHEN order_type = '正常销售'
            THEN invoiceno
        END) AS sales_orders,
        COUNT(DISTINCT CASE
            WHEN order_type = '退货'
            THEN invoiceno
        END) AS return_orders
    FROM dwd_online_retail
    WHERE customer_tag = '登记客户'
      AND customerid IS NOT NULL
      AND TRIM(customerid) <> ''
    GROUP BY customerid
) d
LEFT JOIN dws_customer_sales s
    ON d.customerid = s.customerid
WHERE s.customerid IS NULL
   OR ABS(d.sales_amount - s.sales_amount) > 0.001
   OR ABS(d.return_amount - s.return_amount) > 0.001
   OR d.sales_quantity <> s.sales_quantity
   OR d.return_quantity <> s.return_quantity
   OR d.sales_orders <> s.sales_orders
   OR d.return_orders <> s.return_orders;
SELECT
    s.customerid
FROM dws_customer_sales s
LEFT JOIN (
    SELECT DISTINCT
        customerid
    FROM dwd_online_retail
    WHERE customer_tag = '登记客户'
      AND customerid IS NOT NULL
      AND TRIM(customerid) <> ''
) d
    ON s.customerid = d.customerid
WHERE d.customerid IS NULL;

-- ============================================================
-- 第六部分：商品销售主题维度级对账
--
-- 对账粒度：stockcode
--
-- 从 DWD 按商品编码重新汇总，
-- 与 DWS 商品销售主题表进行比较。
--
-- 正常情况下返回 0 行。
-- ============================================================

SELECT
    d.stockcode,

    d.sales_amount AS dwd_sales_amount,
    s.sales_amount AS dws_sales_amount,

    d.return_amount AS dwd_return_amount,
    s.return_amount AS dws_return_amount,

    d.sales_quantity AS dwd_sales_quantity,
    s.sales_quantity AS dws_sales_quantity,

    d.return_quantity AS dwd_return_quantity,
    s.return_quantity AS dws_return_quantity,

    d.sales_orders AS dwd_sales_orders,
    s.sales_orders AS dws_sales_orders,

    d.return_orders AS dwd_return_orders,
    s.return_orders AS dws_return_orders
FROM (
    SELECT
        stockcode,
        SUM(CASE
            WHEN order_type = '正常销售'
            THEN quantity * unitprice
            ELSE 0
        END) AS sales_amount,
        SUM(CASE
            WHEN order_type = '退货'
            THEN ABS(quantity * unitprice)
            ELSE 0
        END) AS return_amount,
        SUM(CASE
            WHEN order_type = '正常销售'
            THEN quantity
            ELSE 0
        END) AS sales_quantity,
        SUM(CASE
            WHEN order_type = '退货'
            THEN ABS(quantity)
            ELSE 0
        END) AS return_quantity,
        COUNT(DISTINCT CASE
            WHEN order_type = '正常销售'
            THEN invoiceno
        END) AS sales_orders,
        COUNT(DISTINCT CASE
            WHEN order_type = '退货'
            THEN invoiceno
        END) AS return_orders
    FROM dwd_online_retail
    WHERE stockcode IS NOT NULL
      AND TRIM(stockcode) <> ''
    GROUP BY stockcode
) d
LEFT JOIN dws_product_sales s
    ON d.stockcode = s.stockcode
WHERE s.stockcode IS NULL
   OR ABS(d.sales_amount - s.sales_amount) > 0.001
   OR ABS(d.return_amount - s.return_amount) > 0.001
   OR d.sales_quantity <> s.sales_quantity
   OR d.return_quantity <> s.return_quantity
   OR d.sales_orders <> s.sales_orders
   OR d.return_orders <> s.return_orders;

SELECT
    s.stockcode
FROM dws_product_sales s
LEFT JOIN (
    SELECT DISTINCT
        stockcode
    FROM dwd_online_retail
    WHERE stockcode IS NOT NULL
      AND TRIM(stockcode) <> ''
) d
    ON s.stockcode = d.stockcode
WHERE d.stockcode IS NULL;


-- ============================================================
-- 第七部分：国家销售主题维度级对账
--
-- 对账粒度：country
--
-- 从 DWD 按国家重新汇总，
-- 与 DWS 国家销售主题表进行比较。
--
-- 正常情况下返回 0 行。
-- ============================================================

SELECT
    d.country,

    d.sales_amount AS dwd_sales_amount,
    s.sales_amount AS dws_sales_amount,

    d.return_amount AS dwd_return_amount,
    s.return_amount AS dws_return_amount,

    d.sales_quantity AS dwd_sales_quantity,
    s.sales_quantity AS dws_sales_quantity,

    d.return_quantity AS dwd_return_quantity,
    s.return_quantity AS dws_return_quantity,

    d.sales_orders AS dwd_sales_orders,
    s.sales_orders AS dws_sales_orders,

    d.return_orders AS dwd_return_orders,
    s.return_orders AS dws_return_orders,

    d.customer_count AS dwd_customer_count,
    s.customer_count AS dws_customer_count

FROM (
    SELECT
        country,
        SUM(CASE
            WHEN order_type = '正常销售'
            THEN quantity * unitprice
            ELSE 0
        END) AS sales_amount,
        SUM(CASE
            WHEN order_type = '退货'
            THEN ABS(quantity * unitprice)
            ELSE 0
        END) AS return_amount,
        SUM(CASE
            WHEN order_type = '正常销售'
            THEN quantity
            ELSE 0
        END) AS sales_quantity,
        SUM(CASE
            WHEN order_type = '退货'
            THEN ABS(quantity)
            ELSE 0
        END) AS return_quantity,
        COUNT(DISTINCT CASE
            WHEN order_type = '正常销售'
            THEN invoiceno
        END) AS sales_orders,
        COUNT(DISTINCT CASE
            WHEN order_type = '退货'
            THEN invoiceno
        END) AS return_orders,
        COUNT(DISTINCT CASE
            WHEN customer_tag = '登记客户'
             AND customerid IS NOT NULL
             AND TRIM(customerid) <> ''
            THEN customerid
        END) AS customer_count
    FROM dwd_online_retail
    GROUP BY country
) d
LEFT JOIN dws_country_sales s
    ON d.country = s.country
WHERE s.country IS NULL

   OR ABS(d.sales_amount - s.sales_amount) > 0.001

   OR ABS(d.return_amount - s.return_amount) > 0.001

   OR d.sales_quantity <> s.sales_quantity

   OR d.return_quantity <> s.return_quantity

   OR d.sales_orders <> s.sales_orders

   OR d.return_orders <> s.return_orders

   OR d.customer_count <> s.customer_count;
SELECT
    s.country
FROM dws_country_sales s
LEFT JOIN (

    SELECT DISTINCT
        country

    FROM dwd_online_retail
) d
    ON s.country = d.country
WHERE d.country IS NULL;

-- ============================================================
-- 第八部分：检查净销售额计算是否正确
--
-- 统一公式：
-- net_amount = sales_amount - return_amount
--
-- 如果不一致，说明净销售额计算可能有问题。
--
-- 正常情况下四条查询都返回 0 行。
-- ============================================================

SELECT *
FROM dws_sales_day
WHERE ABS(net_amount - (sales_amount - return_amount)) > 0.001;
SELECT *
FROM dws_customer_sales
WHERE ABS(net_amount - (sales_amount - return_amount)) > 0.001;
SELECT *
FROM dws_product_sales
WHERE ABS(net_amount - (sales_amount - return_amount)) > 0.001;
SELECT *
FROM dws_country_sales
WHERE ABS(net_amount - (sales_amount - return_amount)) > 0.001;

-- ============================================================
-- 第九部分：检查国家客单价
--
-- 正常销售客单价：
-- 正常销售金额 / 正常销售订单数
--
-- 如果销售订单数为 0，则客单价应为 0。
--
-- 正常情况下返回 0 行。
-- ============================================================

SELECT

    country,

    sales_amount,

    sales_orders,

    avg_order_value,

    -- 重新计算客单价，用于和原值对比
    CASE
        WHEN sales_orders = 0 THEN 0
        ELSE ROUND(sales_amount / sales_orders, 3)
    END AS recalculated_avg_order_value

FROM dws_country_sales

WHERE ABS(
    avg_order_value -
    CASE
        WHEN sales_orders = 0 THEN 0
        ELSE ROUND(sales_amount / sales_orders, 3)
    END
) > 0.001;

-- ============================================================
-- 第十部分：查看四张 DWS 表的实际数据
-- ============================================================

-- 查看最近 10 天的日销售数据
SELECT *
FROM dws_sales_day
ORDER BY stat_date DESC
LIMIT 10;
-- 查看净销售额最高的 10 位客户
SELECT *
FROM dws_customer_sales
ORDER BY net_amount DESC
LIMIT 10;
-- 查看净销售额最高的 10 个商品
SELECT *
FROM dws_product_sales
ORDER BY net_amount DESC
LIMIT 10;
-- 查看净销售额最高的 10 个国家
SELECT *
FROM dws_country_sales
ORDER BY net_amount DESC
LIMIT 10;

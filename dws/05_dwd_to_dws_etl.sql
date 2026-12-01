-- ============================================================
-- 文件名称：05_dwd_to_dws_etl.sql
-- 所属层级：DWD -> DWS
-- 主要作用：将 DWD 明细数据汇总到四张 DWS 主题表
--
-- 数据来源：
-- dwd_online_retail
--
-- 目标表：
-- dws_sales_day
-- dws_customer_sales
-- dws_product_sales
-- dws_country_sales
--
-- ETL 方式：全量刷新
--
-- 处理流程：
-- 1. 检查业务标签
-- 2. 检查关键字段
-- 3. 开启事务
-- 4. 删除 DWS 旧数据
-- 5. 插入日销售数据
-- 6. 插入客户消费数据
-- 7. 插入商品销售数据
-- 8. 插入国家销售数据
-- 9. 提交事务
-- 10. 检查装载结果
-- ============================================================

USE etl_project;

-- ============================================================
-- 第一步：检查 DWD 中的订单类型
-- 
-- 目的：在汇总前防止异常数据进入DWS
-- 必须先单独执行检查，确认标签正确。
-- ============================================================

SELECT DISTINCT order_type
FROM dwd_online_retail;

SELECT DISTINCT customer_tag
FROM dwd_online_retail; 

-- ============================================================
-- 第二步：检查 DWD 关键字段
--
-- 以下检查正常情况下都应返回 0。
-- 如果出现非 0 结果，应先检查 DWD 清洗逻辑。
-- ============================================================

-- 检查订单编号是否为空
SELECT COUNT(*) AS invalid_invoice_count
FROM dwd_online_retail
WHERE invoiceno IS NULL
    OR TRIM(invoiceno) = '';

-- 检查商品编码是否为空。
SELECT COUNT(*) AS invalid_stockcode_count
FROM dwd_online_retail
WHERE stockcode IS NULL
    OR TRIM(stockcode) = '';

-- 检查订单日期是否为空
SELECT COUNT(*) AS invalid_date_count
FROM dwd_online_retail
WHERE invoicedate IS NULL;

-- 检查国家是否为空
SELECT COUNT(*) AS invalid_country_count
FROM dwd_online_retail
WHERE country IS NULL
    OR TRIM(country) = '';

-- 检查订单类型是否合法
SELECT COUNT(*) AS invalid_order_type_count
FROM dwd_online_retail
WHERE order_type IS NULL
    OR order_type NOT IN ('正常销售','退货');

-- 检查客户标签是否合法
SELECT COUNT(*) AS invalid_customer_tag_count
FROM dwd_online_retail
WHERE customer_tag IS NULL
    OR customer_tag NOT IN ('登记客户','匿名客户');

-- 以上为业务主键/关键字段（维度主键、分组字段、过滤标记）
-- 优化补充检查：购买数量、商品名称、商品单价、客户 ID

-- 购买数量不为0
SELECT COUNT(*) AS invalid_quantity_count
FROM dwd_online_retail
WHERE quantity IS NULL
    OR quantity = 0;

-- 检查商品名称
SELECT COUNT(*) AS invalid_description_count
FROM dwd_online_retail
WHERE description IS NULL
    OR TRIM(description) = '';

-- 检查商品单价
-- 单价可以为0，有赠品
SELECT COUNT(*) AS invalid_unitprice_count
FROM dwd_online_retail
WHERE unitprice IS NULL
    OR unitprice < 0;

-- 登记客户肯定是有ID的
SELECT COUNT(*) AS registered_customer_missing_id_count
FROM dwd_online_retail
WHERE customer_tag = '登记客户'
    AND (
        customerid IS NULL
        OR TRIM(customerid) = ''
    );

-- 检查匿名客户是否错误地带有客户 ID
SELECT COUNT(*) AS anonymous_customer_with_id_count
FROM dwd_online_retail
WHERE customer_tag = '匿名客户'
    AND customerid IS NOT NULL
    AND TRIM(customerid) <> '';

-- ============================================================
-- 第三步：开启事务
--
-- 作用：
-- 将后面四张 DWS 表的删除和插入操作放在一个事务中。
--
-- 如果中途出现错误：
-- 执行 ROLLBACK 可回滚事务
-- ============================================================

START TRANSACTION;

-- ============================================================
-- 第四步：删除四张 DWS 表中的旧数据
--
-- DELETE FROM：
-- 删除表中所有记录，但保留表结构。
--
-- 为什么不用 TRUNCATE？
-- 因为 TRUNCATE 属于 DDL 操作，
-- 在 MySQL 中会隐式提交事务，不适合这里的事务回滚设计。
-- ============================================================

DELETE FROM dws_sales_day;

DELETE FROM dws_customer_sales;

DELETE FROM dws_product_sales;

DELETE FROM dws_country_sales;

-- ============================================================
-- 第五步：日销售主题表 ETL
--
-- 目标表：dws_sales_day
-- 统计粒度：一天一行
-- ============================================================

INSERT INTO dws_sales_day (
    stat_date,
    total_orders,
    sales_orders,
    return_orders,
    sales_quantity,
    return_quantity,
    sales_amount,
    return_amount,
    net_amount,
    customer_count
)
SELECT
    DATE(invoicedate) AS stat_date,
    COUNT(DISTINCT invoiceno) AS total_orders,
    COUNT(DISTINCT CASE
        WHEN order_type = '正常销售'
        THEN invoiceno
    END) AS sales_orders,
    COUNT(DISTINCT CASE
        WHEN order_type = '退货'
        THEN invoiceno
    END) AS return_orders,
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
    -- 净销售额
    SUM(CASE
        WHEN order_type = '正常销售'
        THEN quantity * unitprice
        WHEN order_type = '退货'
        THEN -ABS(quantity * unitprice)
        ELSE 0
    END) AS net_amount,
    COUNT(DISTINCT CASE
        WHEN customer_tag = '登记客户'
        AND customerid IS NOT NULL
        AND TRIM(customerid) <> ''
        THEN customerid
    END) AS customer_count
FROM dwd_online_retail
GROUP BY DATE(invoicedate);


-- ============================================================
-- 第六步：客户消费主题表 ETL
--
-- 目标表：dws_customer_sales
-- 统计粒度：一个登记客户一行
--
-- ============================================================

INSERT INTO dws_customer_sales (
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
)
SELECT
    customerid,
    COUNT(DISTINCT CASE
        WHEN order_type = '正常销售'
        THEN invoiceno
    END) AS sales_orders,
    COUNT(DISTINCT CASE
        WHEN order_type = '退货'
        THEN invoiceno
    END) AS return_orders,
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
        THEN quantity * unitprice
        WHEN order_type = '退货'
        THEN -ABS(quantity * unitprice)
        ELSE 0
    END) AS net_amount,
    MIN(invoicedate) AS first_order_date,
    MAX(invoicedate) AS last_order_date
FROM dwd_online_retail
WHERE customer_tag = '登记客户'
    AND customerid IS NOT NULL
    AND TRIM(customerid) <> ''
GROUP BY customerid;


-- ============================================================
-- 第七步：商品销售主题表 ETL
--
-- 目标表：dws_product_sales
-- 统计粒度：一个商品编码一行
--
-- 商品名称取众数：
-- 同一个商品编码可能出现多个名称（包含脏名称），
-- 选取出现次数最多的名称作为展示名称。
-- 原版 MAX(description) 取的是字典序最大，会取到脏名称，已弃用。
--
-- 注意 MySQL 语法：INSERT 语句的 WITH 必须写在
-- INSERT INTO 表名 (列清单) 之后、SELECT 之前，
-- 写在 INSERT 前面会报 1064 语法错误。
-- ============================================================

INSERT INTO dws_product_sales (
    stockcode,
    description,
    sales_quantity,
    return_quantity,
    sales_amount,
    return_amount,
    net_amount,
    sales_orders,
    return_orders
)

-- 第一步：统计每个商品编码对应的商品名称出现次数
WITH name_count AS (
    SELECT
        stockcode,
        description,
        COUNT(*) AS cnt
    FROM dwd_online_retail
    WHERE stockcode IS NOT NULL
      AND TRIM(stockcode) <> ''
      AND description IS NOT NULL
      AND TRIM(description) <> ''
    GROUP BY stockcode, description
),

-- 第二步：按照出现次数排名，选出每个商品编码最常见的名称
name_rank AS (
    SELECT
        stockcode,
        description,
        ROW_NUMBER() OVER (
            PARTITION BY stockcode
            ORDER BY cnt DESC, description ASC
        ) AS rn
    FROM name_count
),

-- 第三步：每个商品编码只保留一个商品名称
mode_name AS (
    SELECT
        stockcode,
        description
    FROM name_rank
    WHERE rn = 1
)

-- 第四步：统计商品销售指标，写入 DWS 商品汇总表
SELECT
    d.stockcode,
    m.description,

    SUM(CASE
        WHEN d.order_type = '正常销售'
        THEN d.quantity
        ELSE 0
    END) AS sales_quantity,

    SUM(CASE
        WHEN d.order_type = '退货'
        THEN ABS(d.quantity)
        ELSE 0
    END) AS return_quantity,

    SUM(CASE
        WHEN d.order_type = '正常销售'
        THEN d.quantity * d.unitprice
        ELSE 0
    END) AS sales_amount,

    SUM(CASE
        WHEN d.order_type = '退货'
        THEN ABS(d.quantity * d.unitprice)
        ELSE 0
    END) AS return_amount,

    SUM(CASE
        WHEN d.order_type = '正常销售'
        THEN d.quantity * d.unitprice
        WHEN d.order_type = '退货'
        THEN -ABS(d.quantity * d.unitprice)
        ELSE 0
    END) AS net_amount,

    COUNT(DISTINCT CASE
        WHEN d.order_type = '正常销售'
        THEN d.invoiceno
    END) AS sales_orders,

    COUNT(DISTINCT CASE
        WHEN d.order_type = '退货'
        THEN d.invoiceno
    END) AS return_orders

FROM dwd_online_retail d
JOIN mode_name m
    ON d.stockcode = m.stockcode

GROUP BY
    d.stockcode,
    m.description;


-- ============================================================
-- 第八步：国家销售主题表 ETL
--
-- 目标表：dws_country_sales
-- 统计粒度：一个国家或地区一行
--
-- ============================================================

INSERT INTO dws_country_sales (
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
)
SELECT
    country,
        COUNT(DISTINCT CASE
        WHEN order_type = '正常销售'
        THEN invoiceno
    END) AS sales_orders,
    COUNT(DISTINCT CASE
        WHEN order_type = '退货'
        THEN invoiceno
    END) AS return_orders,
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
        THEN quantity * unitprice
        WHEN order_type = '退货'
        THEN -ABS(quantity * unitprice)
        ELSE 0
    END) AS net_amount,
    COUNT(DISTINCT CASE 
        WHEN customer_tag = '登记客户'
         AND customerid IS NOT NULL
         AND TRIM(customerid) <> ''
        THEN customerid
    END) AS customer_count,
    -- 正常销售总金额/正常销售总订单
    COALESCE(
        ROUND(
            SUM(CASE
                WHEN order_type = '正常销售'
                THEN quantity * unitprice
                ELSE 0
            END)
             /
            -- 正常销售订单数，0转NULL防止除零
            NULLIF(
                COUNT(DISTINCT CASE
                    WHEN order_type = '正常销售'
                    THEN invoiceno
                END),
                0
            ),
            3
        ),
        0
    )AS avg_order_value
FROM dwd_online_retail
GROUP BY country;

-- ============================================================
-- 第九步：提交事务
--
-- COMMIT：
-- 将本次四张 DWS 表的修改正式提交。
--
-- 执行前必须确认：
-- 1. 四条 INSERT 均执行成功。
-- 2. 没有出现字段错误或数据类型错误。
--
-- 如果任意 INSERT 失败：
-- 不要执行 COMMIT，应先执行 ROLLBACK。
-- ============================================================

COMMIT;


-- ============================================================
-- 第十步：检查四张 DWS 表的数据量
-- ============================================================

SELECT
    'dws_sales_day' AS table_name,
    COUNT(*) AS row_count
FROM dws_sales_day

UNION ALL

SELECT
    'dws_customer_sales',
    COUNT(*)
FROM dws_customer_sales

UNION ALL

SELECT
    'dws_product_sales',
    COUNT(*)
FROM dws_product_sales

UNION ALL

SELECT
    'dws_country_sales',
    COUNT(*)
FROM dws_country_sales;
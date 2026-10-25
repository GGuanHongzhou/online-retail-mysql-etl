-- 03_ods_to_bad_dwd_etl

-- 1. 清理上轮历史旧表与临时表
DROP TABLE IF EXISTS bad_data_old;

DROP TABLE IF EXISTS dwd_online_retail_old;

DROP TABLE IF EXISTS bad_data_tmp;

DROP TABLE IF EXISTS dwd_online_retail_tmp;

-- 2. 新建临时表，后续使用原子切换
CREATE TABLE bad_data_tmp LIKE bad_data;

CREATE TABLE dwd_online_retail_tmp LIKE dwd_online_retail;

-- 3. 临时表BAD插入脏数据
INSERT
    INTO
    bad_data_tmp
(invoiceno,
    stockcode,
    description,
    quantity,
    invoicedate,
    unitprice,
    customerid,
    country,
    dirty_reason)
SELECT
    invoiceno,
    stockcode,
    description,
    quantity,
    invoicedate,
    unitprice,
    customerid,
    country,
    CASE
        WHEN invoiceno IS NULL
        OR TRIM(invoiceno) = '' THEN '订单编号为空'
        WHEN stockcode IS NULL
        OR TRIM(stockcode) = '' THEN '商品编码为空'
        WHEN description IS NULL
        OR TRIM(description) = '' THEN '商品名称为空'
        WHEN invoicedate IS NULL
        OR TRIM(invoicedate) = '' THEN '订单日期为空'
        WHEN country IS NULL
        OR TRIM(country) = '' THEN '所属国家为空'
        WHEN quantity IS NULL THEN '购买数量字段为NULL'
        WHEN unitprice IS NULL THEN '商品单价字段为NULL'
        WHEN TRIM(quantity) NOT REGEXP '^-?[0-9]+$' THEN '购买数量不是合法数字'
        WHEN TRIM(unitprice) NOT REGEXP '^-?[0-9]+([.][0-9]{1,3})?$' THEN '商品单价不是合法数字'
        -- 日期双层校验：先正则卡格式，再判断真实日期
        WHEN TRIM(invoicedate) NOT REGEXP '^[0-9]{4}/[0-9]{1,2}/[0-9]{1,2} [0-9]{1,2}:[0-9]{2}$' THEN '订单日期格式非法(正则拦截)'
        WHEN STR_TO_DATE(TRIM(invoicedate), '%Y/%m/%d %H:%i') IS NULL THEN '订单日期真实值非法(如2月30日)'
        WHEN CAST(quantity AS SIGNED) = 0 THEN '购买数量等于0,无效订单'
        WHEN CAST(unitprice AS DECIMAL(11, 3)) < 0 THEN '商品单价小于0,非法负数单价'
        ELSE '其他脏数据'
    END AS dirty_reason
FROM
    ods_online_retail
WHERE
    invoiceno IS NULL
    OR TRIM(invoiceno) = ''
    OR stockcode IS NULL
    OR TRIM(stockcode) = ''
    OR description IS NULL
    OR TRIM(description) = ''
    OR invoicedate IS NULL
    OR TRIM(invoicedate) = ''
    OR country IS NULL
    OR TRIM(country) = ''
    OR quantity IS NULL
    OR unitprice IS NULL
    OR TRIM(quantity) NOT REGEXP '^-?[0-9]+$'
    OR TRIM(unitprice) NOT REGEXP '^-?[0-9]+([.][0-9]{1,3})?$'
    OR TRIM(invoicedate) NOT REGEXP '^[0-9]{4}/[0-9]{1,2}/[0-9]{1,2} [0-9]{1,2}:[0-9]{2}$'
    OR STR_TO_DATE(TRIM(invoicedate), '%Y/%m/%d %H:%i') IS NULL
    OR CAST(quantity AS SIGNED) = 0
    OR CAST(unitprice AS DECIMAL(11, 3)) < 0;

-- 4. 临时表插入DWD干净数据 
INSERT
    INTO
    dwd_online_retail_tmp
(invoiceno,
    stockcode,
    description,
    quantity,
    invoicedate,
    unitprice,
    customerid,
    country,
    order_type,
    customer_tag)
SELECT
    TRIM(invoiceno),
    TRIM(stockcode),
    TRIM(description),
    CAST(quantity AS SIGNED),
    STR_TO_DATE(TRIM(invoicedate), '%Y/%m/%d %H:%i'),
    CAST(unitprice AS DECIMAL(11, 3)),
    TRIM(customerid),
    TRIM(country),
    -- 订单标签
    CASE
        WHEN TRIM(invoiceno) LIKE 'C%'
        OR CAST(quantity AS SIGNED) < 0 THEN '退货'
        ELSE '正常销售'
    END AS order_type,
    -- 客户标签
    CASE
        WHEN customerid IS NULL
        OR TRIM(customerid) = '' THEN '匿名客户'
        ELSE '登记客户'
    END AS customer_tag
FROM
    ods_online_retail
WHERE
    invoiceno IS NOT NULL
    AND TRIM(invoiceno) <> ''
    AND stockcode IS NOT NULL
    AND TRIM(stockcode) <> ''
    AND description IS NOT NULL
    AND TRIM(description) <> ''
    AND invoicedate IS NOT NULL
    AND TRIM(invoicedate) <> ''
    AND country IS NOT NULL
    AND TRIM(country) <> ''
    AND quantity IS NOT NULL
    AND unitprice IS NOT NULL
    AND TRIM(quantity) REGEXP '^-?[0-9]+$'
    AND TRIM(unitprice) REGEXP '^-?[0-9]+([.][0-9]{1,3})?$'
    AND TRIM(invoicedate) REGEXP '^[0-9]{4}/[0-9]{1,2}/[0-9]{1,2} [0-9]{1,2}:[0-9]{2}$'
    AND STR_TO_DATE(TRIM(invoicedate), '%Y/%m/%d %H:%i') IS NOT NULL
    AND CAST(quantity AS SIGNED) <> 0
    AND CAST(unitprice AS DECIMAL(11, 3)) >= 0;
-- 允许 0 元赠品，只拦截负数

-- 5. 原子切换 
RENAME TABLE 
    bad_data TO bad_data_old,
    bad_data_tmp TO bad_data,
    dwd_online_retail TO dwd_online_retail_old,
    dwd_online_retail_tmp TO dwd_online_retail;

-- 6. 数据校验
SELECT
  (SELECT COUNT(*) FROM ods_online_retail) AS ods_count,
  (SELECT COUNT(*) FROM dwd_online_retail) AS dwd_count,
  (SELECT COUNT(*) FROM bad_data) AS bad_count,
  (SELECT COUNT(*) FROM dwd_online_retail) + (SELECT COUNT(*) FROM bad_data) AS sumk_db_count;
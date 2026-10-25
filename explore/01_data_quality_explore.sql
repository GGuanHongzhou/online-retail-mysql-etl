-- =============================================
-- explore/01_data_quality_explore.sql
-- 前置数据探查脚本
-- 目的：扫描ODS原始数据异常、边界值，确定清洗规则
-- 探查维度：日期格式、数量格式、单价格式、退货标识、空客户ID等
-- 探查执行结果截图路径：../screenshots/explore/
-- =============================================

-- 1. 检查日期格式不符合 yyyy/mm/dd hh:mm 的记录样例
select distinct invoicedate
from ods_online_retail
where trim(invoicedate) NOT REGEXP '^[0-9]{4}/[0-9]{1,2}/[0-9]{1,2} [0-9]{1,2}:[0-9]{2}$'
limit 20;

-- 2. 统计日期无法被str_to_date解析的脏日期数量
select count(*) 解析失败数量
from ods_online_retail
where str_to_date(trim(invoicedate),'%Y/%m/%d %H:%i') is null;

-- 3. 查找quantity不是纯整数的异常值
select distinct quantity
from ods_online_retail
where trim(quantity) not regexp '^-?[0-9]+$';

-- 4. 查找quantity首尾含空格的记录
select distinct quantity
from ods_online_retail
where quantity != trim(quantity)
limit 20;

-- 5. 查找unitprice格式异常记录（兼容最多3位小数）
select  distinct unitprice
from ods_online_retail
where trim(unitprice) not regexp '^-?[0-9]+(\\.[0-9]{1,3})?$'
limit 20;

-- 6. 统计合法格式下单价=0的记录（赠品样品）
select count(*) 单价为0
from ods_online_retail
where cast(unitprice as decimal(10,3)) = 0 and trim(unitprice) regexp '^-?[0-9]+(\\.[0-9]{1,3})?$';

-- 7. 核对退货两条口径冲突场景：负数数量但不是C开头订单 / C开头订单但数量非负
select sum(case when cast(quantity as signed) < 0 and invoiceno not regexp '^C' then 1 else 0 end) 负数_非退货单,
	sum(case when invoiceno regexp '^C' and cast(quantity as signed) >= 0 then 1 else 0 end) 退货单_非负
from ods_online_retail
where quantity regexp '^-?[0-9]+$';

-- 8. 查看客户ID为空/空字符串的匿名订单
select invoiceno,
    stockcode,
    description,
    quantity,
    invoicedate,
    unitprice,
    customerid,
    country
from ods_online_retail
where trim(customerid) is null or trim(customerid) = ''
limit 10;
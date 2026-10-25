-- create——bad_dwd_table

create table if not exists bad_data(
    invoiceno varchar(100) comment '订单编号',
    stockcode varchar(100) comment '商品编码',
    description varchar(255) comment '商品名称',
    quantity varchar(100) comment '购买数量',
    invoicedate varchar(100) comment '订单日期',
    unitprice varchar(100) comment '商品单价',
    customerid varchar(100) comment '客户ID',
    country varchar(100) comment '所属国家',
    dirty_reason varchar(100) comment '脏数据原因'
) engine=innodb
default charset=utf8mb4
collate=utf8mb4_unicode_ci
comment '零售数据-脏数据表，保存校验不通过的原始字符串数据';

create table if not exists dwd_online_retail(
    invoiceno varchar(100) comment '订单编号',
    stockcode varchar(100) comment '商品编码',
    description varchar(255) comment '商品名称',
    quantity int comment '购买数量',
    invoicedate datetime comment '订单日期',
    unitprice decimal(11,3) comment '商品单价',
    customerid varchar(100) comment '客户ID',
    country varchar(100) comment '所属国家',
    order_type varchar(20) comment '订单类型(正常销售/退货)',
    customer_tag varchar(20) comment '客户标签(登记客户/匿名客户)'
) engine=innodb
default charset=utf8mb4
collate=utf8mb4_unicode_ci
comment '零售明细-清洗DWD层,完成类型转换与数据校验';


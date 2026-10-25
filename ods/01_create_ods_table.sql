-- 01_create_ods_table

create database if not exists etl_project
default character set utf8mb4
default collate utf8mb4_unicode_ci;

use etl_project;

create table if not exists ods_online_retail(
    invoiceno varchar(100) comment '订单编号',
    stockcode varchar(100) comment '商品编码',
    description varchar(255) comment '商品名称',
    quantity varchar(100) comment '购买数量',
    invoicedate varchar(100) comment '订单日期',
    unitprice varchar(100) comment '商品单价',
    customerid varchar(100) comment '客户ID',
    country varchar(100) comment '所属国家'
) engine=innodb
default charset=utf8mb4
collate=utf8mb4_unicode_ci
comment '零售原始数据-ODS层,全部原样存储,不做类型转换';

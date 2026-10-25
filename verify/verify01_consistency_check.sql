-- ETL分流守恒校验：ODS总数 = DWD + bad_data
SELECT
  (SELECT COUNT(*) FROM ods_online_retail) AS ods_count,
  (SELECT COUNT(*) FROM dwd_online_retail) AS dwd_count,
  (SELECT COUNT(*) FROM bad_data) AS bad_count,
  (SELECT COUNT(*) FROM dwd_online_retail) + (SELECT COUNT(*) FROM bad_data) AS sum_db_count;

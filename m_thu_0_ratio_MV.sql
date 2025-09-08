SELECT road_code, vse_op, empty_op, ratio, road_name
FROM m_thu_0_ratio
WHERE ew_dt >= '{start_date}' and ew_dt < '{end_date}'
SELECT road_name,
       road_code,
       depo_br,
       dep_name_short,
       a_id,
       tab_nums,
       tab_nums_count,
       bw_dt,
       ew_dt,
       work_time_hours,
       work_time_hours_total,
       link
FROM m_thu_0
WHERE ew_dt >= '{start_date}' and ew_dt < '{end_date}'
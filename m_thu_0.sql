WITH p_oper_0 AS
         (SELECT DISTINCT
              tech_03b_3 as road_code, depo_br,a_id, STRING_AGG(tab_num || ',' || tab_num8 || ',' || pn || ',' || id_dp,';') as tab_nums, MIN(bw_dt) bw_dt, MAX(ew_dt) ew_dt
          FROM rrcomm_03b
          WHERE doc_pr_d = False and
		    p_oper in (0) and ew_dt >= '{start_date}' and ew_dt < '{end_date}'
  		    and depo_br in (SELECT dep_code FROM sp_dep WHERE prizn = 'ЦТ')
          GROUP BY
              tech_03b_3, depo_br,a_id
          ORDER BY bw_dt)
SELECT dep.road as road_name
        , p_oper_0.road_code
        , p_oper_0.depo_br
        , dep.dep_name_short, p_oper_0.a_id
        , p_oper_0.tab_nums
        , array_length(string_to_array(tab_nums, ';'), 1) AS tab_nums_count
        , p_oper_0.bw_dt, p_oper_0.ew_dt
        , (EXTRACT(EPOCH FROM ew_dt-bw_dt)/60/60) as work_time_hours
        , (MAX((EXTRACT(EPOCH FROM ew_dt-bw_dt)/60/60)) OVER (PARTITION BY a_id)) * (MAX(array_length(string_to_array(tab_nums, ';'), 1)) OVER (PARTITION BY a_id)) AS work_time_hours_total
        , ('romul.gvc.oao.rzd:8080/SASStoredProcess/do?_program=/OCRVFoundation/AOM/Daily/SP/tu3vcu&id='||a_id) as link
FROM p_oper_0
LEFT JOIN (SELECT DISTINCT * FROM sp_dep) AS dep on p_oper_0.depo_br = dep.dep_code
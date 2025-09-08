SELECT thu_2.a_id, thu_2.road_name, thu_2.dep_name_short,thu_2.depo_br, bw_dt, ew_dt
     , STRING_AGG (DISTINCT tab_nums,'/') as tab_nums_all
     , MAX(tab_nums_count) as tab_nums_count
     , COUNT((sec_mod::text || ',' || sec_num || ',' || sec_code::text)) as sec_count
     , MAX(work_time_hours_total) AS work_time_hours_total
--      , MAX(prog_time_hours_total) AS prog_time_hours_total
     , CASE WHEN SUM(prog_time_hours2 * tab_nums_count)  > MAX(work_time_hours_total) THEN ROUND(SUM(prog_time_hours2 * tab_nums_count), 2) ELSE SUM(prog_time_hours2 * tab_nums_count) END AS prog_time_hours_total
     , SUM(raskhod_fact_v) AS raskhod_fact_v_sum
     , SUM(raskhod_fact_v) / MAX(work_time_hours_total) as ud_raskhod_doc
     , ('http://romul.gvc.oao.rzd:8080/SASStoredProcess/do?_program=/OCRVFoundation/AOM/Daily/SP/tu3vcu&id='||a_id::text) as link
FROM (WITH p_oper_2 AS
               (SELECT DISTINCT
                    tech_03b_3 as road_code
                              , depo_br
                              , string_agg(DISTINCT mm_id::text,';') mm_id
                              , a_id
                              , STRING_AGG (tab_num || ',' || tab_num8 || ',' || pn || ',' || id_dp,';' ORDER BY pn) as tab_nums
                              , rrcomm_03b_s.sec_mod
                              , sec_num
                              , sec_code
                              , bw_dt
                              , ew_dt
                              , b_dt
                              , e_dt
                              , LEAD(b_dt) OVER (PARTITION by a_id) up_bdt
--                         , COALESCE (LEAD(b_dt) OVER (PARTITION by a_id ORDER BY a_id, b_dt, e_dt), e_dt) up_bdt
                              , id_st,
                        (fuel_v_1 - fuel_v_2)/1000 AS raskhod_fact_v,
                        ((fuel_v_1 - fuel_v_2)/1000) / (EXTRACT(EPOCH FROM e_dt-b_dt)/60/60) as ud_raskhod,
                    (EXTRACT(EPOCH FROM ew_dt-bw_dt)/60/60) as work_time_hours,
                    (EXTRACT(EPOCH FROM e_dt-b_dt)/60/60) as prog_time_hours
                FROM rrcomm_03b as rrcomm_03b_s
                WHERE doc_pr_d = False and (sec_mod BETWEEN 501 and 699) and
                        p_oper in (2) and ew_dt >= '{start_date}' and ew_dt < '{end_date}'
                  and depo_br in (SELECT dep_code FROM sp_dep WHERE prizn = 'ЦТ')
                  --только те документы, по которым явка и убытие проиизошли в 01.2023
                GROUP BY
                    tech_03b_3,depo_br,a_id,rrcomm_03b_s.sec_mod,sec_num,sec_code,bw_dt,ew_dt,b_dt,e_dt,id_st,fuel_v_1,fuel_v_2
                ORDER BY a_id, b_dt, e_dt)
      SELECT dep.road as road_name, p_oper_2.road_code, dep.dep_name_short, depo_br, mm_id, a_id, tab_nums, sec_mod, sec_num, sec_code, bw_dt, ew_dt, b_dt, e_dt
           , up_bdt
           , id_st, raskhod_fact_v, ud_raskhod
           , work_time_hours
           , (EXTRACT(EPOCH FROM ew_dt-bw_dt)/60/60) * array_length(string_to_array(tab_nums, ';'), 1) as work_time_hours_total
           , prog_time_hours
           , EXTRACT(EPOCH FROM e_dt - b_dt)/60/60 + COALESCE (CASE WHEN EXTRACT(EPOCH FROM up_bdt - e_dt)/60/60 >0 THEN 0 ELSE EXTRACT(EPOCH FROM up_bdt - e_dt)/60/60 END, 0) prog_time_hours2
--            , (EXTRACT(EPOCH FROM e_dt-b_dt)/60/60) * array_length(string_to_array(tab_nums, ';'), 1) as prog_time_hours_total
           , array_length(string_to_array(tab_nums, ';'), 1) AS tab_nums_count
           , ('romul.gvc.oao.rzd:8080/SASStoredProcess/do?_program=/OCRVFoundation/AOM/Daily/SP/tu3vcu&id='||mm_id::text) as link
      FROM p_oper_2
               LEFT JOIN (SELECT DISTINCT * FROM sp_dep) AS dep on p_oper_2.depo_br = dep.dep_code
      ORDER BY a_id, b_dt, e_dt) thu_2
GROUP BY a_id, road_name, dep_name_short, depo_br, bw_dt, ew_dt
--HAVING (SUM(raskhod_fact_v) / SUM(work_time_hours)) <= {low_ud} --ud_raskhod_doc
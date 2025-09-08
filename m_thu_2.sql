WITH p_oper_2 AS
         (SELECT DISTINCT
              tech_03b_3 as road_code
                        , depo_br
--                         , string_agg(DISTINCT mm_id::text,';') mm_id
                        , mm_id
                        , a_id
                        , STRING_AGG (tab_num || ',' || tab_num8 || ',' || pn || ',' || id_dp,';' ORDER BY pn) as tab_nums
                        , rrcomm_03b.sec_mod
                        , sec_num
                        , sec_code
                        , bw_dt
                        , ew_dt
                        , b_dt
                        , e_dt
                        , id_st,
                  (fuel_v_1 - fuel_v_2)/1000 AS raskhod_fact_v,
                  ((fuel_v_1 - fuel_v_2)/1000) / (EXTRACT(EPOCH FROM e_dt-b_dt)/60/60) as ud_raskhod,
              (EXTRACT(EPOCH FROM ew_dt-bw_dt)/60/60) as work_time_hours,
              (EXTRACT(EPOCH FROM e_dt-b_dt)/60/60) as prog_time_hours
          FROM rrcomm_03b
          WHERE doc_pr_d = False and (sec_mod BETWEEN 501 and 699) and
                  p_oper in (2) and ew_dt >= '{start_date}' and ew_dt < '{end_date}'
            and depo_br in (SELECT dep_code FROM sp_dep WHERE prizn = 'ЦТ')
          --только те документы, по которым явка и убытие проиизошли в 01.2023
          GROUP BY
              tech_03b_3,depo_br,
              mm_id ,
              a_id,rrcomm_03b.sec_mod,sec_num,sec_code,bw_dt,ew_dt,b_dt,e_dt,id_st,fuel_v_1,fuel_v_2
          ORDER BY sec_mod, sec_num, sec_code, b_dt)
SELECT dep.road as road_name, p_oper_2.road_code as road_code, dep.dep_name_short, depo_br, mm_id, a_id, tab_nums, sec_mod, sec_num, sec_code, bw_dt, ew_dt, b_dt, e_dt, id_st, raskhod_fact_v, ud_raskhod
     , work_time_hours
     , (EXTRACT(EPOCH FROM ew_dt-bw_dt)/60/60) * array_length(string_to_array(tab_nums, ';'), 1) as work_time_hours_total
     , prog_time_hours
     , (EXTRACT(EPOCH FROM e_dt-b_dt)/60/60) * array_length(string_to_array(tab_nums, ';'), 1) as prog_time_hours_total
     , array_length(string_to_array(tab_nums, ';'), 1) AS tab_nums_count
     , ('romul.gvc.oao.rzd:8080/SASStoredProcess/do?_program=/OCRVFoundation/AOM/Daily/SP/tu3vcu&id='||mm_id::text) as link
FROM p_oper_2
LEFT JOIN (SELECT DISTINCT * FROM sp_dep) AS dep on p_oper_2.depo_br = dep.dep_code
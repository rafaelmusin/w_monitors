WITH p_oper_2 AS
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
                        , CASE WHEN fuel_v_1 - fuel_v_2 > 0 then (fuel_v_1 - fuel_v_2)/1000 ELSE 0 END AS raskhod_fact_v
                        , (EXTRACT(EPOCH FROM ew_dt-bw_dt)/60/60) as work_time_hours
          FROM rrcomm_03b as rrcomm_03b_s
          WHERE doc_pr_d = False and (sec_mod BETWEEN 501 and 699) and
              p_oper not in (0) and ew_dt >= '{start_date}' and ew_dt < '{end_date}'
              and depo_br in (SELECT dep_code FROM sp_dep WHERE prizn = 'ЦТ')
          GROUP BY tech_03b_3,depo_br,a_id,rrcomm_03b_s.sec_mod,sec_num,sec_code,bw_dt,ew_dt,b_dt,e_dt,fuel_v_1,fuel_v_2
          ORDER BY a_id, b_dt, e_dt)
SELECT dep.road as road_name, p_oper_2.road_code, dep.dep_name_short, depo_br, mm_id, a_id, tab_nums, sec_mod, sec_num, sec_code, bw_dt, ew_dt, b_dt, e_dt
     , raskhod_fact_v
     , work_time_hours
     , array_length(string_to_array(tab_nums, ';'), 1) AS tab_nums_count
FROM p_oper_2
LEFT JOIN (SELECT DISTINCT * FROM sp_dep) AS dep on p_oper_2.depo_br = dep.dep_code
ORDER BY a_id, b_dt, e_dt;
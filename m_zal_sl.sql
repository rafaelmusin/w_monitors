WITH zal_sl_final AS
    (WITH zal_sl_2 AS
        (WITH zal_sl AS
            (SELECT DISTINCT
                tech_03b_3 as road_code
                          , depo_br
                          , string_agg(DISTINCT mm_id::text,';') mm_id
                          , a_id
                          , asoup_id
                          , p_oper
                          , STRING_AGG (tab_num || ',' || tab_num8 || ',' || pn || ',' || id_dp,';' ORDER BY pn) as tab_nums
                          , rrcomm_03b.sec_mod
                          , sec_num
                          , sec_code
                          , bw_dt
                          , ew_dt
                          , b_dt
                          , e_dt
                          , id_st
                          , fuel_v_1/1000 as fuel_v_1
                          , fuel_v_2/1000 as fuel_v_2
                          , CASE WHEN p_oper = 2 THEN (fuel_v_1 - fuel_v_2)/1000 ELSE 0 END AS raskhod_fact_v
                          , CASE WHEN p_oper in (3,4) THEN (fuel_v_2 - fuel_v_1)/1000 ELSE 0 END AS zaliv_fact
                          , CASE WHEN p_oper = 2 THEN (((fuel_v_1 - fuel_v_2)/1000)/(EXTRACT(EPOCH FROM e_dt-b_dt)/60/60))::real ELSE 0 END AS ud_raskhod
                          , (EXTRACT(EPOCH FROM ew_dt-bw_dt)/60/60) as work_time_hours
                          , (EXTRACT(EPOCH FROM e_dt-b_dt)/60/60) as prog_time_hours
            FROM rrcomm_03b
            WHERE doc_pr_d = False and (sec_mod BETWEEN 501 and 699) and
		    p_oper in (2, 3) and ew_dt >= '{start_date}' and ew_dt < '{end_date}'
		    and depo_br in (SELECT dep_code FROM sp_dep WHERE prizn = 'ЦТ')
              --только те документы, по которым явка и убытие произошли в 01.2023
            GROUP BY
                tech_03b_3,depo_br,a_id,asoup_id,p_oper,rrcomm_03b.sec_mod,sec_num,sec_code,bw_dt,ew_dt,b_dt,e_dt,id_st,fuel_v_1,fuel_v_2
            ORDER BY sec_mod, sec_num, sec_code, b_dt)
        SELECT *,
                lead(p_oper) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS up_p_oper,
                lag(p_oper) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS down_p_oper,
                lead(ud_raskhod) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS up_ud_raskhod_fact_v,
                lag(ud_raskhod) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS down_ud_raskhod_fact_v,
                lead(raskhod_fact_v) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS up_raskhod_fact_v,
                lag(raskhod_fact_v) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS down_raskhod_fact_v,
                lag(zaliv_fact) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS down_zaliv_fact,
                lead(zaliv_fact) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS up_zaliv_fact,
                lead(b_dt) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS up,
                lag(e_dt) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS down,
                lag(fuel_v_1) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS f_1_down,
                lead(fuel_v_1) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS f_1_up,
                lag(fuel_v_2) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS f_2_down,
                lead(fuel_v_2) OVER (PARTITION BY sec_mod, sec_num, sec_code) AS f_2_up
        FROM zal_sl)
    SELECT *, 'Прогрев после заправки' type
    FROM zal_sl_2
    WHERE (f_1_up = fuel_v_2 or f_2_down = fuel_v_1) and
          (ud_raskhod > {up_ud} AND down_p_oper in (3,4) AND raskhod_fact_v >= down_zaliv_fact*0.5) OR (p_oper in (3,4) and up_p_oper = 2 and up_ud_raskhod_fact_v > {up_ud} AND up_raskhod_fact_v >= zaliv_fact*0.5)
    UNION ALL
    SELECT *, 'Прогрев до заправки' type
    FROM zal_sl_2
    WHERE (f_1_up = fuel_v_2 or f_2_down = fuel_v_1) and
        (ud_raskhod > {up_ud} AND up_p_oper in (3,4) AND raskhod_fact_v >= up_zaliv_fact*0.5) OR (p_oper in (3,4) and down_p_oper = 2 and down_ud_raskhod_fact_v > {up_ud} AND down_raskhod_fact_v >= zaliv_fact*0.5))
SELECT
    dep.road as road_name,
    zal_sl_final.road_code,
    dep.dep_name_short,
    depo_br,
    mm_id,
    a_id,
    p_oper,
    tab_nums,
    sec_mod,
    sec_num,
    sec_code,
    b_dt,
    e_dt,
    raskhod_fact_v,
    zaliv_fact,
    ud_raskhod,
    work_time_hours,
    prog_time_hours,
    type,
    ('romul.gvc.oao.rzd:8080/SASStoredProcess/do?_program=/OCRVFoundation/AOM/Daily/SP/tu3vcu&id='||a_id::text) as link
FROM zal_sl_final
LEFT JOIN (SELECT DISTINCT * FROM sp_dep) AS dep on zal_sl_final.depo_br = dep.dep_code
ORDER BY sec_mod, sec_num, sec_code, b_dt
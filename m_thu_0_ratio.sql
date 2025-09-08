WITH empty as
    (SELECT DISTINCT
        tech_03b_3::text as road_code, depo_br,a_id, STRING_AGG(DISTINCT tab_num || ',' || tab_num8 || ',' || pn || ',' || id_dp,';') as tab_nums, MIN(bw_dt) bw_dt, MAX(ew_dt) ew_dt,  SUM(p_oper) p_oper
    FROM rrcomm_03b
    WHERE doc_pr_d = False and
            ew_dt >= '{start_date}' and ew_dt < '{end_date}'
	    and depo_br in (SELECT dep_code FROM sp_dep WHERE prizn = 'ЦТ')
    GROUP BY
        tech_03b_3, depo_br,a_id
    ORDER BY bw_dt)
SELECT foo.*, dep.road as road_name  FROM (SELECT road_code, COUNT(a_id) as vse_op, Count(CASE WHEN p_oper = 0 THEN a_id END) as empty_op, ((Count(CASE WHEN p_oper = 0 THEN a_id END)::float /  COUNT(a_id)::float)) as ratio
FROM empty
GROUP BY road_code) as foo
LEFT JOIN (SELECT DISTINCT road_code, road FROM sp_dep) AS dep using(road_code)
ORDER BY ratio DESC
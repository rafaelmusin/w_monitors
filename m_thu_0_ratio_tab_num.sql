WITH final_table as (
    SELECT work_year, work_month, road_code, tab_nums,
           SUM(COALESCE(count_thu,0)) + SUM(COALESCE(count_tu,0)) total_docs,
	   SUM(COALESCE(count_tu, 0)) sum_count_tu,
           SUM(count_thu) sum_count_thu,
           SUM(COALESCE(count_filled_thu, 0)) sum_count_filled_thu,
           SUM(COALESCE(count_empty_thu, 0)) sum_count_empty_thu,
    --        SUM(count_empty_thu) sum_count_empty_thu,
           SUM(COALESCE(count_empty_thu, 0)) / (SUM(COALESCE(count_thu,0)) + SUM(COALESCE(count_tu,0))) * 100 empty_thu_ratio
    --        SUM(count_empty_thu) / SUM(count_thu) empty_thu_ratio
    FROM tu_thu_count_time_ct
    WHERE work_year = '{start_year}'::integer AND work_month = '{start_month}'::integer and count_empty_thu is not null
    GROUP BY work_year, work_month, road_code, tab_nums
    ORDER BY road_code, empty_thu_ratio DESC, sum_count_empty_thu DESC)
SELECT work_year,
       work_month,
       road_code,
       road road_name,
       tab_nums,
       total_docs,
       sum_count_tu,
       sum_count_thu,
       sum_count_filled_thu,
       sum_count_empty_thu,
       empty_thu_ratio
FROM final_table
LEFT JOIN (SELECT DISTINCT sp_dep.road_code,
                        sp_dep.road
        FROM sp_dep) sp USING (road_code)
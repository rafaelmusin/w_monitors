with
    loc_time as (
        select mm_id, BEG_ACCEPT_DT, END_RETURN_DT
        from rrcomm_02b
        where doc_pr_d = False and vsl_input = -1 and cast(beg_accept_dt as DATE) >= '{date1}' and cast(beg_accept_dt as DATE) < '{date2}'
        group by mm_id, BEG_ACCEPT_DT, end_return_dt),
    pass_1 as (
        select mm_id, pas_dep as pas_dep_1, pas_arr as pas_arr_1, bw2_dt
        from rrcomm_08b
        where doc_pr_d = False and pas_num = 1 and cast(pas_dep as DATE) >= '{date1}' and cast(pas_dep as DATE) < '{date2}'
        group by mm_id, pas_dep, pas_arr, bw2_dt),
    pass_2 as (
        select mm_id, pas_dep as pas_dep_2, pas_arr as pas_arr_2
        from rrcomm_08b
        where doc_pr_d = False and pas_num = 2 and cast(pas_dep as DATE) >= '{date1}' and cast(pas_dep as DATE) < '{date2}'
        group by mm_id, pas_dep, pas_arr),
    tu3 as (
        select depo_br, mm_id, tab_num8, bw_dt, ew_dt, 'tu-3' as "table_name"
        FROM rrcomm_01b
        where doc_pr_d = False and tab_num8 <> 0 and cast(ew_dt as DATE) >= '{date1}' and cast(ew_dt as DATE) < '{date2}'),
    thu3 as (
        select max(depo_br) as depo_br, max(mm_id) as mm_id, tab_num8, min(BW_DT) as bw_dt, max(EW_DT) as ew_dt, 'thu-3' as "table_name"
        from rrcomm_03b
        where doc_pr_d = false and tab_num8 <> 0 and cast(ew_dt as DATE) >= '{date1}' and cast(ew_dt as DATE) < '{date2}'
        group by a_id, tab_num8
    ),
    sp_st_final as
        (
            with sp_st_0 as
                     (select id as id_0, st_name as st_name_0, road_code as road_code_0, road as road_0, esr_id as esr_id_0
                      from sp_st),
                 sp_st_1 as
                     (select id as id_1, st_name as st_name_1, road_code as road_code_1, road as road_1, esr_id as esr_id_1
                      from sp_st)
            select depo_br,
                   mm_id,
                   st_0,
                   st_name_0,
                   road_code_0,
                   road_0,
                   esr_id_0,
                   st_1,
                   st_name_1,
                   road_code_1,
                   road_1,
                   esr_id_1
            from rrcomm_10b
                     left join sp_st_0 on (sp_st_0.id_0 = rrcomm_10b.st_0)
                     left join sp_st_1 on (sp_st_1.id_1 = rrcomm_10b.st_1)
            where doc_pr_d = false and doc_date >= '{date1}' and doc_date < '{date2}'),
    sp_dep1 as
        (
            select dep_code,
                   dep_name_word,
                   road as road_dep,
                   prizn
            from sp_dep
        )
select *,
       (CASE
            WHEN pas_arr_1 IS NULL THEN 0
            WHEN pas_arr_1 < end_return_dt THEN 1
            else 0
           END)
           as "passenger_following_before_work"
from (
         Select all_mm.*, dep_name_word,
                road_dep,
                prizn, pas_dep_1, pas_arr_1, pas_dep_2, pas_arr_2, beg_accept_dt, end_return_dt, bw2_dt,
                st_0,
                st_name_0,
                road_code_0,
                road_0,
                esr_id_0,
                st_1,
                st_name_1,
                road_code_1,
                road_1,
                esr_id_1, ((EXTRACT(EPOCH FROM (end_return_dt - bw_dt))/3600) -
                           (CASE
                                WHEN end_return_dt IS NULL THEN 0
                                WHEN pas_arr_1 IS NULL THEN 0
                                WHEN (bw_dt < bw2_dt and bw2_dt IS NOT NULL) THEN EXTRACT(EPOCH FROM (bw2_dt - bw_dt)) / 3600
                                WHEN end_return_dt > pas_arr_1 THEN EXTRACT(EPOCH FROM (pas_arr_1 - bw_dt)) / 3600
                                else 0
                               END)) as "continuous_working",
                (EXTRACT(EPOCH FROM (ew_dt - bw_dt))/3600) as "total_time",
                ((CASE
                      WHEN pas_arr_1 IS NULL THEN 0
                      WHEN (bw_dt < bw2_dt and bw2_dt IS NOT NULL) THEN EXTRACT(EPOCH FROM (bw2_dt - bw_dt)) / 3600
                      WHEN end_return_dt < pas_arr_1 THEN EXTRACT(EPOCH FROM (ew_dt - end_return_dt)) / 3600
                      else EXTRACT(EPOCH FROM (pas_arr_1 - bw_dt)) / 3600
                    END)
                    +
                 (CASE
                      WHEN pas_arr_2 IS NULL THEN 0
                      WHEN end_return_dt < pas_arr_2 THEN EXTRACT(EPOCH FROM (ew_dt - end_return_dt)) / 3600
                     END))
                    as "passenger_following"
         FROM
             (SELECT *
              FROM thu3
              UNION
              SELECT *
              FROM tu3
             ) as all_mm
                 left join pass_1 on all_mm.mm_id = pass_1.mm_id
                 left join pass_2 on all_mm.mm_id = pass_2.mm_id
                 left join loc_time on all_mm.mm_id = loc_time.mm_id
                 left join sp_st_final on (all_mm.mm_id = sp_st_final.mm_id)
                 and (all_mm.depo_br = sp_st_final.depo_br)
                 left join sp_dep1 on (sp_dep1.dep_code = all_mm.depo_br)
         order by tab_num8, ew_dt) as FF
where prizn = 'ЦТ';
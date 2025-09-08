SELECT Distinct dep_name_short, dep_code as depo_br
FROM sp_dep
WHERE road = '{road}'
 and dep_code in (SELECT dep_code FROM sp_dep WHERE prizn = 'ЦТ')
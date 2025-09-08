# импотрируем библиотеки
import asyncio

from wwo_hist import retrieve_hist_data
import time
import datetime
import pandas as pd
import psycopg2
from psycopg2 import Error
import os
from time import sleep
import re
import requests
from sqlalchemy import create_engine
import os
from requests.exceptions import ConnectionError
import m_constants as constants

# создаем подключение к базе

connection = psycopg2.connect(**constants.CONN_PARAMS)

db_config = {
    'user': constants.CONN_PARAMS['user'],  # имя пользователя
    'pwd': constants.CONN_PARAMS['password'],  # пароль
    'host': constants.CONN_PARAMS['host'],  # адрес сервера
    'port': constants.CONN_PARAMS['port'],  # порт подключения
    'db': constants.CONN_PARAMS['database'],  # название базы данных
}

connection_string = 'postgresql+psycopg2://{}:{}@{}:{}/{}'.format(db_config['user'], db_config['pwd'], db_config['host'], db_config['port'], db_config['db'])
engine = create_engine(connection_string)

print(type(engine))

# собираем координаты и периоды, по которым отсутствуют данные по погоде

query = '''
WITH rr4 AS (WITH rr2 as (SELECT rrcomm_03b.*
                               ,CASE
                                    WHEN id_st = '0' or st.coord is NULL
                                        THEN (dep.coord)
                                    ELSE (st.coord)
        END location
                          FROM (SELECT * FROM rrcomm_03b WHERE doc_pr_d=False and p_oper=2) as rrcomm_03b
                                   LEFT JOIN (SELECT DISTINCT id, coord FROM sp_st_new) AS st ON rrcomm_03b.id_st::integer = st.id
                                   LEFT JOIN (SELECT DISTINCT dep_code, coord FROM sp_dep) AS dep ON rrcomm_03b.depo_br = dep.dep_code)
             SELECT rr2.*
                  , temp.tempc
             FROM rr2
                      LEFT JOIN (SELECT DISTINCT tempc, date_time, location FROM sp_wwo) AS temp ON rr2.location = temp.location and temp.date_time = date_trunc('hour', rr2.b_dt)
             WHERE extract(year FROM ew_dt) > 2020 and ew_dt < now()::date
               and tempc IS NULL
             ORDER BY b_dt)
SELECT location
--      , TO_CHAR(DATE_TRUNC('month', MIN(bw_dt)), 'DD-MON-YYYY') AS start_date
     , DATE_TRUNC('month', MIN(bw_dt)::date)::date AS start_date
--      , TO_CHAR(DATE_TRUNC('month', MAX(ew_dt)) + INTERVAL '1 month - 1 day', 'DD-MON-YYYY') AS end_date
     , (DATE_TRUNC('month', MAX(ew_dt)::date) + INTERVAL '1 month - 1 day')::date AS end_date
FROM rr4
GROUP BY location
'''
coord = pd.read_sql(query, engine)
coord = coord[['location','start_date','end_date']]
coord = coord[~coord.isna().any(axis=1)]
print(f'Координат для загрузки: {coord.shape[0]}')
# Создаем пустой df для сбора информации по погоде

data_wwo = pd.DataFrame()
coords_loaded = []

# Создадим функцию для определения нового списка координат с учетом уже выгруженных

def new_coords(coord):
    # file_list = list(data_wwo['location'])
    file_list = list(coords_loaded)
    coord = coord.query('location not in @file_list')
    return coord

# Функция по скачиванию данных по погоде с сохранением в csv

def wwo(coord, key, start_date, end_date):
    # global data_wwo
    frequency = 1
    start_date = start_date
    end_date = end_date
    api_key = key
    location_list = [coord]

    hist_weather_data = retrieve_hist_data(api_key,
                                           location_list,
                                           start_date,
                                           end_date,
                                           frequency,
                                           location_label = False,
                                           export_csv = False,
                                           store_df = True)

    return pd.DataFrame(hist_weather_data[0])

# получаем адрес текущей папки

current_directory = os.getcwd()

# Открываем файл с ключами для чтения
file_path = current_directory+"/weather_keys.txt"
with open(file_path, "r") as file:
    # Читаем строки из файла и удаляем символы переноса строки
    keys = [line.strip() for line in file.readlines()]

# Вызов функции к каждой строчке df с координатами и периодами

print(f'Всего координат для загрузки: {len(coord)}')
if len(coord)>0:
    init_len=len(coord)
    full_count=0
    keys_it = iter(keys)
    while full_count<init_len:
        act_key = next(keys_it, None)
        if act_key==None:
            print('Ждем две минуты!')
            time.sleep(120)
            keys_it = iter(keys)
        else:
            for index, row in coord.iterrows():
                try:
                    print()
                    print(full_count)
                    print(datetime.datetime.now())
                    print(row['location'], act_key, row['start_date'], row['end_date'])

                    data_wwo = wwo(row['location'], act_key, row['start_date'], row['end_date'])
                    # обрабатываем df: приводим названия столбцов к нижнему регистру, меняем типы данных, применяем сортировку
                    if data_wwo.shape[0]>0:
                        data_wwo.columns = [x.lower() for x in list(data_wwo.columns)]
                        data_wwo['date_time'] = data_wwo['date_time'].astype('datetime64')
                        data_wwo['totalsnow_cm'] = data_wwo['totalsnow_cm'].astype('float').astype('int')
                        data_wwo['sunhour'] = data_wwo['sunhour'].astype('float').astype('int')
                        data_wwo['precipmm'] = data_wwo['precipmm'].astype('float').astype('int')
                        data_wwo = data_wwo.sort_values(by=['location', 'date_time'])
                        data_wwo.to_sql('sp_wwo', engine, if_exists='append', index=False)
                        print('Таблица добавлена в базу!')
                    else:
                        pass

                    full_count += 1
                    time.sleep(30)
                    print('Все окей!')
                    coords_loaded.append(row['location'])
                except Exception as e:
                    print("Ошибка:", e)
                    coord = new_coords(coord)
                    print('ОШИБКА!!!')
                    break
else:
    print('По всем координатам за нужные промежутки времени имеется температура')

if data_wwo.shape[0]>0:
    cursor = connection.cursor()
    print('Приступаю к очистке дубликатов')
    request=f'''WITH cte AS (SELECT CTID,
                row_number() OVER (PARTITION BY location, date_time) AS row_num FROM sp_wwo)
                DELETE FROM sp_wwo where CTID in (Select CTID FROM cte where row_num >1)'''
    try:
        cursor.execute(request)
        connection.commit()
    except(Exception, Error) as error:
        print("Ошибка при работе с PostgreSQL", error)
    cursor.close()
    print('Очистка дубликатов завершена')
print('Вся работа завершена')
#%%

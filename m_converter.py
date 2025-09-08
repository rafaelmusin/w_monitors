import subprocess
import os
from datetime import datetime
from dateutil.relativedelta import relativedelta
import sys
import shutil
import time
from pathlib import Path
try:
    from dotenv import load_dotenv  # type: ignore
    load_dotenv()
except Exception:
    pass
print_start = datetime.now()
start_secs = time.time()
print(f'Начинаю работу... {print_start}')


# конвертер ipynb напрямую через терминал
# jupyter nbconvert --to webpdf --no-input /path/to/monitors/monitors.ipynb
# jupyter nbconvert --to pdf --no-input /path/to/monitors/monitors.ipynb

### начало пояснений
# структура запроса
# 1. python /path/to/monitors/m_converter.py - обязательная часть с адресом .py файла
# 2. далее мы формируем 2 аргумента (списка) БЕЗ СКОБОК, ЗАПЯТЫЕ - В РАМКАХ ОДНОГО СПИСКА, ПРОБЕЛ РАЗДЕЛЯЕТ АРГУМЕНТЫ формата [start_date_1,start_date_2,start_date_3,start_date_4] [end_date_1,end_date_2,end_date_3,end_date_4]. Может быть 1,2,3,4... дат, но начало и конец отдельно друг от друга
# 3. далее мы формируем список с дорогами. Тут несколько вариантов:
    # передаем пустой аргумент '' или вообще ничего не передаем - тогда дорога не фильтруется никак
    # передаем одну дорогу типа 'ДВОСТ' - тогда все периоды начало-конец из первых аргументов считаются для данной конкретной дороги
    # передаем две и более разных дороги - тогда под каждую дорогу по пордяку возьмется соответствующая порядку комбинация начало-конец из первых аргументов. если дорог меньше, чем периодов, запросы сформируются только под имеющиеся дороги

# пример запроса в терминал
# запросы без дорог на все периоды + 5 нарастающим итогом
    # с пустым списком дорог
    # python /path/to/monitors/m_converter.py 2023-01-01,2023-02-01,2023-03-01,2023-04-01,2023-05-01,2023-06-01,2023-01-01 2023-02-01,2023-03-01,2023-04-01,2023-05-01,2023-06-01,2023-07-01,2023-07-01 ''
    # без дорог вообще
    # python /path/to/monitors/m_converter.py 2023-01-01,2023-02-01,2023-03-01,2023-04-01,2023-05-01,2023-06-01,2023-01-01 2023-02-01,2023-03-01,2023-04-01,2023-05-01,2023-06-01,2023-07-01,2023-07-01
# запрос на июнь/июль и 6м2023 для ДВОСТ
    # python /path/to/monitors/m_converter.py 2023-06-01,2023-01-01 2023-07-01,2023-07-01 'ДВОСТ'
    # python /path/to/monitors/m_converter.py 2023-07-01,2023-01-01 2023-08-01,2023-08-01
    # python /path/to/monitors/m_converter.py 2022-01-01 2023-01-01
# запрос на июнь для ДВОСТ и СВЕРД
    # python /path/to/monitors/m_converter.py 2023-06-01,2023-06-01 2023-07-01,2023-07-01 'ДВОСТ','СВЕРД'
    # python /path/to/monitors/m_converter.py 2023-06-01,2023-06-01 2023-07-01,2023-07-01 'ДВОСТ','СВЕРД'
### конец пояснений

## определяем директорию проекта кроссплатформенно
current_directory = str(Path(__file__).resolve().parent)

# Получение списка значений из аргументов командной строки и преобразование значений из строкового формата в список
values = [value.split(',') for value in sys.argv[1:]]
# берем список дат начала отчета
start_dates = values[0]
# берем список дат конца отчета
end_dates = values[1]

# делаем список дорог
# если мы ничего не передали после дат, то будет ошибка, try не сработает, переходим к except
try:
    # если что-то передали (дорогу, дороги или ''), проверяем, есть ли переданное в списке наших дорог
    # если есть, то смотрим сколько всего уникальных дорог передали в командную строку
    # если одну, то умножаем ее на количество дат
    # если несколько, значит мы передали под каждую дату начала-конца свою дорогу
    if values[2] and any(r in ['ОКТ', 'КЛНГ', 'МОСК', 'ГОРЬК', 'СЕВ', 'С-КАВ', 'Ю-ВОСТ', 'ПРИВ', 'КБШ', 'СВЕРД', 'Ю-УР', 'З-СИБ', 'КРАС', 'В-СИБ', 'ЗАБ', 'ДВОСТ'] for r in values[2]):
        # roads = values[2] if len(values[2]) > 1 else values[2] * len(start_dates)
        roads = values[2] * len(start_dates) if len(list(set(values[2]))) == 1 else values[2]
    else:
        # если дорог нет в командной строке, то заполняем список ''
        roads = [''] * len(start_dates)
# если мы ничего не передали, то список roads формируется из пустых значений '' * количество дат
except:
    roads = [''] * len(start_dates)

# прогоняем в цикле переданные переменные
for start_date, end_date, road in zip(start_dates, end_dates, roads):
    print(start_date,end_date,road)

    # определяем тип выгрузки: месячная или нарастающим - для формирования названий папок и файлов
    start_date = datetime.strptime(start_date, '%Y-%m-%d')
    end_date = datetime.strptime(end_date, '%Y-%m-%d')
    end_date2 = end_date - relativedelta(months=1)
    delta = relativedelta(end_date, start_date)
    lag = delta.years * 12 + delta.months

    # блок для определения названий
    # определяем комбинацию месяц-год: если месячный отчет - формат MM.YYYY
    if lag == 1:
        month_year = f"{start_date.month}.{start_date.year}"
    # определяем комбинацию месяц-год: если нарастающий отчет - формат MM.YYYY-MM.YYYY
    else:
        month_year = f"{start_date.month}.{start_date.year}-{end_date2.month}.{end_date2.year}"
    # назначаем название папки с учетом того, для дороги этот отчет или в целом
    if road != '':
        new_folder_name = f"{month_year}_{road}"
    else:
        new_folder_name = month_year
    print(new_folder_name)

    # формируем команду кроссплатформенно
    ipynb_path = os.path.join(current_directory, 'monitors.ipynb')
    output_dir = os.path.join(current_directory, 'Мониторы', 'Сеть' if road=='' else os.path.join('Дороги', road), new_folder_name)
    os.makedirs(output_dir, exist_ok=True)
    output_file = os.path.join(output_dir, f'{new_folder_name}_monitors')

    # Переменные окружения для nbconvert
    env = os.environ.copy()
    env['START'] = str(start_date.date())
    env['END'] = str(end_date.date())
    env['NEW_FOLDER_NAME'] = new_folder_name
    if road != '':
        env['ROAD'] = road

    # Выполняем nbconvert напрямую без shell-склеек
    cmd = [
        'jupyter', 'nbconvert', '--execute', '--to', 'webpdf', '--no-input',
        '--output', output_file,
        ipynb_path
    ]
    print('Running:', ' '.join(cmd))
    subprocess.run(cmd, check=False, env=env)

print(f'Завершил работу... {datetime.now()}')
print(f'Ушло {(time.time() - start_secs)/60} минут')


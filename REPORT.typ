#set document(
  title: "Домашнее задание 6 — Статический анализ и CI",
  author: "ВШЭ",
)

#set page(
  paper: "a4",
  margin: (top: 2cm, bottom: 2cm, left: 2cm, right: 1.8cm),
  numbering: "1 / 1",
  header: align(right, text(size: 8.5pt, fill: luma(110))[Домашнее задание 6 — Статический анализ и CI]),
)

#set text(
  font: "Liberation Sans",
  size: 10pt,
  lang: "ru",
  fill: luma(25),
)

#set par(justify: true, leading: 0.62em)
#set heading(numbering: "1.1.")

#show heading.where(level: 1): it => {
  v(0.9em)
  block(
    width: 100%,
    below: 0.55em,
    stroke: (bottom: 0.8pt + rgb("#1d4ed8")),
    inset: (bottom: 4pt),
    text(size: 13pt, weight: "bold", fill: rgb("#1e3a8a"), it),
  )
}

#show heading.where(level: 2): it => {
  v(0.6em)
  text(size: 11pt, weight: "bold", fill: rgb("#1f2937"), it)
  v(0.25em)
}

#show raw.where(block: true): it => block(
  width: 100%,
  fill: rgb("#f8fafc"),
  stroke: 0.6pt + rgb("#cbd5e1"),
  radius: 4pt,
  inset: 8pt,
  text(font: "Liberation Mono", size: 8pt, it),
)

#show raw.where(block: false): it => highlight(
  fill: rgb("#f1f5f9"),
  radius: 2pt,
  extent: 1pt,
  text(font: "Liberation Mono", size: 8.3pt, it),
)

#show table: it => {
  set par(justify: false)
  set text(size: 8.8pt)
  it
}

#let badge_ok = box(
  fill: rgb("#dcfce7"),
  stroke: 0.5pt + rgb("#16a34a"),
  inset: (x: 5pt, y: 2pt),
  radius: 3pt,
  text(size: 8.5pt, weight: "bold", fill: rgb("#15803d"))[PASS (0)],
)

#block(
  width: 100%,
  fill: rgb("#eff6ff"),
  stroke: (left: 3pt + rgb("#2563eb")),
  radius: 4pt,
  inset: 12pt,
)[
  #text(size: 16pt, weight: "bold", fill: rgb("#1e3a8a"))[Отчёт по Домашнему заданию 6] \
  #text(size: 11pt, fill: rgb("#334155"))[Статический анализ Python-проекта и автоматизация проверок в GitHub Actions]
  #v(6pt)
  #grid(
    columns: (auto, 1fr),
    gutter: 6pt,
    [*Репозиторий GitHub:*], link("https://github.com/LunkezB/hse-task6-static-analysis-ci")[`https://github.com/LunkezB/hse-task6-static-analysis-ci`],
    [*CI Workflow:*], [`.github/workflows/static-analysis.yml`],
    [*Фактический отчёт:*], [Автоматически формируется в CI (`reports/static-analysis-report.md`), публикуется в Job Summary и загружается как artifact `static-analysis-report`],
    [*Стек проверки:*], [Python 3.12, OpenJDK 17, `black 26.12.0`, `flake8 7.5.0`, `flake8-cognitive-complexity 0.1.0`, `pyrefly 1.5.3`, `vulture 2.16`, `bandit 1.9.4`, `pytest 8.1.1`],
  )
]

= Общая сводка результатов

Все 6 статических анализаторов и прогон 71 теста `pytest` автоматизированы в `.github/workflows/static-analysis.yml` и выполняются строго последовательно с `set -eo pipefail` — *без* «зелёных заглушек» (`|| true`, `continue-on-error: true`) и *без единой* директивы подавления `# noqa`, `# type: ignore`, `# nosec` в `src/`.

#table(
  columns: (auto, 0.9fr, 1.8fr, 1.7fr, 1.2fr, auto),
  inset: 5pt,
  align: (center, left, left, left, left, center),
  fill: (x, y) => if y == 0 { rgb("#e2e8f0") } else if calc.odd(y) { white } else { rgb("#f8fafc") },
  stroke: 0.5pt + rgb("#cbd5e1"),
  [*№*], [*Инструмент*], [*Команда*], [*До исправлений*], [*После*], [*Статус*],
  [1], [`black`], [`black --check --diff .`], [7 файлов `src/` + 5 `tests/`; 1 ошибка AST (`AccountManager.py`, exit 123)], [17 files unchanged], badge_ok,
  [2], [`flake8`], [`flake8 src --extend-ignore=CCR001`], [56 замечаний + `E999` (+ 25 скрытых в `AccountManager.py`)], [0 замечаний], badge_ok,
  [3], [`CCR001`], [`flake8 src --select=CCR001 --max-cognitive-complexity=7`], [4 метода `> 7` (`11`, `8`, `9`, `8`)], [0 замечаний (все `<= 7`)], badge_ok,
  [4], [`pyrefly`], [`pyrefly check` (`pyrefly.toml`)], [39 ошибок (18 реальных после снятия `IndentationError`)], [0 ошибок (0 `# type: ignore`)], badge_ok,
  [5], [`vulture`], [`vulture src` `vulture_whitelist.py`], [39 замечаний + ошибка парсинга `AccountManager.py`], [0 замечаний], badge_ok,
  [6], [`bandit`], [`bandit -r src`], [16 уязвимостей (3 High, 6 Medium, 7 Low)], [0 уязвимостей (0 `# nosec`)], badge_ok,
  [7], [`pytest`], [`pytest -v`], [4 ошибки collection (`IndentationError`)], [71 passed (на чистой БД)], badge_ok,
)

= Критический блокер исходного кода (`IndentationError`)

В исходном архиве файл `src/ru/hse/client/AccountManager.py` содержал синтаксическую ошибку отступа на строке 97: метод `def call_register(...)` был объявлен на уровне модуля (0 пробелов), тогда как его тело имело отступ 8 пробелов, а следующий метод `def call_login(...)` — 4 пробела.

```python
# ДО (AccountManager.py:97)
def call_register(self, login: str, password: str) -> OperationResponse:
        assert self.server_auth_data is not None
```

Последствия этого дефекта:
- `black` завершался с кодом `123` (`failed to parse source file AST`);
- `flake8` останавливал разбор файла на `E999 IndentationError`;
- `vulture` и `bandit` пропускали `AccountManager.py` из анализа;
- `pyrefly` выдавал более 20 каскадных ошибок `missing-attribute` и `parse-error`;
- `pytest` падал на этапе сборки тестов (4 ошибки collection).

После восстановления отступа метода (4 пробела внутри `class AccountManager`) были сняты все скрытые замечания внутри `AccountManager.py` и включены в дальнейший разбор.

= Подробный разбор по шагам цепочки

== Шаг 1. `black` — проверка форматирования

*Команда:* `black --check --diff .`

*Вывод ДО:*
```text
would reformat src/ru/hse/OperationException.py, IAccountDataSource.py, IAuthorizationSource.py,
               client/Client.py, Account.py, OperationResponse.py, client/ApiClient.py
error: cannot format src/ru/hse/client/AccountManager.py: failed to parse source file AST (line 117)
Oh no! 7 files would be reformatted, 3 files would be left unchanged, 1 file would fail to reformat.
EXIT_CODE=123
```

*Обоснование изменений:* исправлен `IndentationError`, отформатированы все Python-файлы проекта (`src/`, `tests/`, `vulture_whitelist.py`) по стандарту Black (ширина строки 88, двойные кавычки, переводы строк в конце файлов). Проверка всего репозитория (`black --check --diff .`) гарантирует также успешность проверки `black --check --diff src`.

*Вывод ПОСЛЕ:*
```text
All done! 17 files would be left unchanged.
EXIT_CODE=0
```

== Шаг 2. `flake8` — стиль и базовые ошибки

*Команда:* `flake8 src --extend-ignore=CCR001`

*Вывод ДО (исходный + скрытые ошибки `AccountManager.py`):*
```text
Account.py:        F401 'string' unused; F821 undefined name 'random'; 9x E501; W292
OperationResponse: F401 'Optional', 'Union', 'javaobj', 'JavaInt'; E203 whitespace before ':'; E305; 14x E501; W292
AccountManager.py: E999 IndentationError -> после фикса: F401 ('atexit', 'threading', 'collections', 'Dict');
                   F811 duplicate 'Lock'; E225 missing whitespace around '|'; 18x E501
ApiClient.py:      F401 'closing', 'urlencode'; F821 undefined name 'timeout'; E303; W293; 8x E501; W292
Client.py / интерфейсы / OperationException.py: E501, W292
EXIT_CODE=1
```

*Обоснование изменений в коде и конфигурации `.flake8`:*
1. Удалены все неиспользуемые и дублирующиеся импорты (`F401`, `F811`).
2. Устранены неопределённые имена (`F821`): `random` в `Account.__init__` удалён вместе с мёртвым полем `_private_key`; блок `if timeout == -999: import time; time.sleep("5")` в `ApiClient.withdraw` удалён как нерабочий искусственный дефект.
3. Создан минимальный файл `.flake8`:
```ini
[flake8]
max-line-length = 88
extend-ignore = E203
```
   - `max-line-length = 88` согласует ограничение длины строки с `black` (88 против стандартных 79 у `flake8`).
   - `extend-ignore = E203` фиксирует стандартную совместимость с пробелами перед `:` в срезах Black. Поскольку CLI-флаг `--extend-ignore=CCR001` перезаписывает `extend-ignore` из `.flake8`, в `OperationResponse._parse_response_with_body` вычисление начала среза дополнительно вынесено в локальные переменные (`rest_start`, `payload_start`), что полностью исключает `E203` при любых флагах запуска.

*Вывод ПОСЛЕ:* `0 замечаний, EXIT_CODE=0`.

== Шаг 3. `flake8-cognitive-complexity` — когнитивная сложность (`CCR001 <= 7`)

*Команда:* `flake8 src --select=CCR001 --max-cognitive-complexity=7`

*Вывод ДО:*
```text
src/ru/hse/Account.py:25:5: CCR001 Cognitive complexity is too high (11 > 7)
src/ru/hse/Account.py:49:5: CCR001 Cognitive complexity is too high (8 > 7)
src/ru/hse/Account.py:69:5: CCR001 Cognitive complexity is too high (9 > 7)
src/ru/hse/OperationResponse.py:56:5: CCR001 Cognitive complexity is too high (8 > 7)
EXIT_CODE=1
```

*Обоснование рефакторинга:*
- *`Account.withdraw` (11 -> 2), `Account.deposit` (8 -> 2), `Account.get_balance` (9 -> 2):* длинные однотипные ветвления `if/elif` с вложенными проверками `isinstance(response.body, float)` заменены на общий статический метод `_map_response(response, static_responses, float_codes)` (сложность 4). Все нюансы поведения каждого метода сохранены на 100%.
- *`OperationResponse.from_string` (8 -> 3):* удалена недостижимая ветка `elif False: return 42`, разбор формата `code|mode|payload` вынесен в `_parse_response_with_body` (сложность 4).
- Дополнительно декомпозированы методы в `AccountManager` (`_record_error_response`, `_create_account`, константы `frozenset`) и `Client` (`_process_new_exceptions`, `_unwrap_balance_response`) для устранения дублирования и снижения сложности с граничных 7 до 2–3.

*Вывод ПОСЛЕ:* `0 замечаний, EXIT_CODE=0`.

== Шаг 4. `pyrefly` — статический анализ типов

*Команда:* `pyrefly check` (конфигурация `pyrefly.toml` из архива не ослаблялась).

*Вывод ДО (18 реальных ошибок после исправления отступа `AccountManager.py`, + 1 warning `requests`):*
```text
Account.py:15,17       unknown-name (`random`), unsupported-operation (`list[None]` item assignment)
OperationResponse:103  not-callable (`return sb()` — реальный баг TypeError в __str__)
OperationResponse:114  bad-function-definition (`def helper_function()` без self)
AccountManager:52,80   2x bad-argument-type (`str | None` передаётся в параметр `password: str`)
AccountManager:65,94   2x bad-argument-count (`OperationException` принимает 1 аргумент, передано 2)
AccountManager:142     bad-argument-type (`get_active_session(): Optional[int]` передан в `int`)
AccountManager:174     missing-argument `resp` + 2x unexpected-keyword (`code`, `body` в `OperationException`)
ApiClient:31,33,41     unknown-name (`timeout`), bad-argument-type (`time.sleep("5")`),
                       bad-override-param-name (`deposit(..., amount)` вместо `balance`)
Client.py:23,40,58     3x bad-index (`Collection[OperationException]` не поддерживает срез `[size:]`)
EXIT_CODE=1
```

*Обоснование исправлений (без `# type: ignore`):*
- `Account.py`: удалён мёртвый `_private_key`, добавлены полные аннотации (`login: str`, `active_session: Optional[int]`, типы методов).
- `OperationResponse.py`: исправлен баг `return sb()` -> `return sb`; удалён `helper_function`; статические предопределённые экземпляры аннотированы как `ClassVar["OperationResponse"]`.
- `AccountManager.py`: исправлены все 3 ошибочных вызова конструктора `OperationException` (обёрнуты в `OperationException(OperationResponse(...))`); добавлены явные проверки на `None` для сужения типов `hashed` и `session`; возвращаемый тип `get_exceptions()` уточнён с `Collection[OperationException]` до `List[OperationException]` (устраняет 3x `bad-index` в `Client.py`).
- `ApiClient.py`: удалён блок `timeout == -999`, параметр `amount` в `deposit` переименован в `balance` в соответствии с `IAccountDataSource`, добавлены аннотации и `types-requests` в `requirements-dev.txt`.
- `Client.py`: добавлены полные аннотации конструктора (`Union[str, IAuthorizationSource]`, `Optional[IAccountDataSource]`) и всех методов.

*Вывод ПОСЛЕ:* `INFO 0 errors`, `EXIT_CODE=0`.

== Шаг 5. `vulture` — поиск мёртвого кода

*Команда:* `vulture src vulture_whitelist.py`

*Вывод ДО (35 замечаний после снятия `IndentationError`):*
```text
Account.py:60          unreachable code after 'return' (`return 42`, 100%)
AccountManager.py:1,5  unused imports 'atexit', 'Dict' (90%)
ApiClient.py:1,2,93,96 unused imports 'closing', 'urlencode'; unused method 'ping_server';
                       unused method 'ping'; unused variable 'retry_count' (100%)
Client.py:7,16         unused class 'Client'; unused method 'get_account_manager' (60%)
IAuthorizationSource   unused method 'ping'; unused variable 'retry_count' (100%)
OperationResponse.py   unused imports 'Union', 'javaobj', 'JavaInt'; 8x unused '*_RESPONSE';
                       unsatisfiable 'if' (`elif False`, 100%); unused 'helper_function' + unreachable `print`
EXIT_CODE=3
```

*Разделение на реальный мёртвый код и белый список `vulture_whitelist.py`:*
1. *Удалено как реальный мёртвый код:* `Account._private_key`, `return 42` в `Account.deposit`, `elif False: return 42`, `OperationResponse.helper_function()` с недостижимым `print(...)`, `ApiClient.ping_server`, все неиспользуемые импорты. Параметр `retry_count` в `ApiClient.ping` задействован в цикле повторных попыток `for _ in range(max(1, retry_count)):`.
2. *Добавлено в `vulture_whitelist.py` с обоснованием:*
   - `IAuthorizationSource.ping` и `ApiClient.ping` — часть контракта абстрактного интерфейса;
   - `Client.get_account_manager` — публичный метод-хук для white-box тестирования;
   - 8 предопределённых констант `OperationResponse.*_RESPONSE` / `NULL_ARGUMENT_EXCEPTION` — публичный API библиотеки.

*Вывод ПОСЛЕ:* `0 замечаний, EXIT_CODE=0`.

== Шаг 6. `bandit` — анализ уязвимостей

*Команда:* `bandit -r src` (без фильтрации по уровню серьёзности)

*Вывод ДО (16 уязвимостей: 3 High, 6 Medium, 7 Low):*

#table(
  columns: (auto, auto, 1.55fr, 1.45fr, 2.0fr),
  inset: 4.5pt,
  fill: (x, y) => if y == 0 { rgb("#e2e8f0") } else if calc.odd(y) { white } else { rgb("#f8fafc") },
  stroke: 0.5pt + rgb("#cbd5e1"),
  [*Код*], [*Уровень*], [*Локация*], [*Уязвимость*], [*Исправление (без `# nosec`)*],
  [`B311`], [Low], [`Account.py:15`], [`random.Random` (CWE-330)], [Удалён вместе с мёртвым `_private_key`.],
  [`B403`], [Low], [`OperationResponse.py:2`], [`import pickle` (CWE-502)], [Заменён на `json.dumps(obj)` + `.encode("utf-8")`.],
  [`B110`], [Low], [`OperationResponse.py:76`], [`except ...: pass`], [Явный `except (ValueError, RuntimeError): return ...`.],
  [`B107`], [Low], [`AccountManager.py:29`], [`password: str = ""` (CWE-259)], [Дефолт изменён на `Optional[str] = None`.],
  [`B101`], [Low (3x)], [`AccountManager.py`], [`assert self.server_auth_data`], [Явная проверка `if self.server_auth_data is None`.],
  [`B404`], [Low], [`ApiClient.py:4`], [`import subprocess`], [Удалён импорт `subprocess`.],
  [`B602`], [*High* (2x)], [`ApiClient.py:94,97`], [`Popen(..., shell=True)` (CWE-78)], [`ping_server` удалён; `ping` переписан через `socket.getaddrinfo`.],
  [`B501`], [*High*], [`ApiClient.py:53`], [`verify=False` (CWE-295)], [Удалён `verify=False`, TLS-проверка включена.],
  [`B113`], [*Medium* (6x)], [`ApiClient.py`], [`requests.post` без `timeout` (CWE-400)], [Вынесено в `_post()` с `timeout=10`.],
)

*Вывод ПОСЛЕ:* `No issues identified` (`Low: 0, Medium: 0, High: 0, #nosec: 0`), `EXIT_CODE=0`.

== Шаг 7. Тестирование (`pytest`) и выявленные баги интеграции

1. *Баг нулевой сессии (`session_id = 0`) на чистой БД HSQLDB:* при первом запуске `HomeTask04Java.jar` на пустой БД первый зарегистрированный пользователь получает `session_id = 0` (`java.lang.Long(0)`). Из-за буквального портирования Java-проверок `!= null` в булевы выражения Python (`if answer and isinstance(answer, int)` в `AccountManager.call_register`, `if not session` в `AccountManager.call_logout`, `assert account.active_session` в `TestServerClientSystem.py`) значение `0` ошибочно считалось ложным. Все три проверки переведены на `is None` / `is not None` и `isinstance(answer, int) and not isinstance(answer, bool)`.
2. *Гонка старта Javalin в CI (`404 Not Found` на `ubuntu-latest`):* анализ байткода `ApiServer.<init>` показал, что `Javalin.start(7000)` открывает TCP-порт до регистрации маршрутов `/`, `/register`, `/login`. В `TestServerClientSystem._wait_port` ожидание TCP-порта заменено на ожидание `HTTP 200` от `GET http://127.0.0.1:7000/` с завершением регистрации маршрутов.

*Итог `pytest -v` на чистой БД:* `71 passed, EXIT_CODE=0`.

= Дополнительный анализ `tests/` (`vulture` и `bandit`)

== Анализ `vulture tests` (117 замечаний)

#table(
  columns: (1.5fr, auto, 1.2fr, 2.5fr),
  inset: 4.5pt,
  fill: (x, y) => if y == 0 { rgb("#e2e8f0") } else if calc.odd(y) { white } else { rgb("#f8fafc") },
  stroke: 0.5pt + rgb("#cbd5e1"),
  [*Символ*], [*Кол-во*], [*Классификация*], [*Обоснование*],
  [`return_value`], [78], [Ложное срабатывание], [Служебный атрибут `unittest.mock`, читается внутри фреймворка моков.],
  [`side_effect`], [5], [Ложное срабатывание], [Служебный атрибут `unittest.mock` для сценариев вызовов.],
  [`server_for_tests`], [1], [Ложное срабатывание], [Автофикстура `@pytest.fixture(scope="module", autouse=True)`, вызывается `pytest`.],
  [`encoded_password`], [28], [*Реальный мёртвый код*], [Вычисляется, но не используется в моках и `assert` (наследие Java Mockito).],
  [`encodedIncorrect`], [3], [*Реальный мёртвый код*], [Аналогично, неиспользуемая переменная в `TestServerlessAccountManagerAuth.py`.],
  [`manager`], [1], [*Реальный мёртвый код*], [`manager = None` в `TestServerlessAccountManagerAuth.py:282` (артефакт Java).],
  [`activeSession`], [1], [*Реальный мёртвый код / баг теста*], [`a.activeSession = session_id` в `TestServerlessClientIntegrationAuth.py` (строка 183, опечатка camelCase вместо `active_session` — создаёт динамический неиспользуемый атрибут).],
)

Итого по `vulture tests`: *84 ложных срабатывания* (моки и фикстура) и *33 реальных случая мёртвого кода* (включая найденный дефект в тесте).

== Анализ `bandit -r tests` (182 замечания, все `LOW`)

#table(
  columns: (auto, auto, 1.3fr, 2.8fr),
  inset: 4.5pt,
  fill: (x, y) => if y == 0 { rgb("#e2e8f0") } else if calc.odd(y) { white } else { rgb("#f8fafc") },
  stroke: 0.5pt + rgb("#cbd5e1"),
  [*Код*], [*Кол-во*], [*Классификация*], [*Обоснование*],
  [`B101`], [142], [Ложное срабатывание], [`assert` — основной механизм проверок в `pytest` (критично только для prod-кода с `-O`).],
  [`B105`], [33], [Ложное срабатывание], [Тестовые фиктивные строки `"somePassword"` / `"wrongPassword"` не являются реальными секретами.],
  [`B110`], [2], [Допустимо в teardown], [Безопасное гашение исключений при остановке фонового Java-процесса в фикстуре.],
  [`B311`], [2], [Ложное срабатывание], [`randint(0, 2000)` используется для рандомизации тестовых логинов, не для криптографии.],
  [`B404`, `B603`, `B607`], [3], [Ложное срабатывание], [Запуск локального тестового сервера `Popen(["java", "-jar", jar_path.name])` без `shell=True` и без внешнего ввода.],
)

= Автоматизация в GitHub Actions и верификация

Workflow `.github/workflows/static-analysis.yml` срабатывает на `push` и `pull_request`, разворачивает Python 3.12 и Temurin JDK 17, устанавливает `requirements.txt` и `requirements-dev.txt`, последовательно выполняет все 6 проверок + `pytest -v` без `|| true` и `continue-on-error: true`, сохраняет вывод каждого шага в `reports/static-analysis-report.md`, публикует его в `$GITHUB_STEP_SUMMARY` и загружает как артефакт `static-analysis-report` (`actions/upload-artifact@v4`). Повторный прогон всей цепочки после финальных правок подтверждает код возврата `0` на каждом шаге.

# Отчёт по Домашнему заданию 6 — Статический анализ и CI

- **Публичный репозиторий GitHub:** https://github.com/LunkezB/hse-task6-static-analysis-ci
- **Workflow GitHub Actions:** `.github/workflows/static-analysis.yml`
- **Фактическая часть отчёта:** формируется автоматически при каждом успешном прогоне GitHub Actions в `reports/static-analysis-report.md`, публикуется в `Job Summary` и загружается как artifact `static-analysis-report`.
- **Окружение верификации:** Python 3.12, OpenJDK 17+ (для системных тестов `HomeTask04Java.jar`), `black 26.12.0`, `flake8 7.5.0`, `flake8-cognitive-complexity 0.1.0`, `pyrefly 1.5.3`, `vulture 2.16`, `bandit 1.9.4`, `pytest 8.1.1`.

---

## 1. Общая сводка результатов

Все 6 этапов статического анализа и прогон всех 71 теста `pytest` автоматизированы в `.github/workflows/static-analysis.yml` и выполняются последовательно с `set -eo pipefail` — **без** `|| true`, `continue-on-error: true`, а также **без единой** директивы подавления `# noqa`, `# type: ignore`, `# nosec` в `src/`.

| № | Инструмент | Команда | До исправлений | После исправлений | Код возврата |
|---|---|---|---|---|---|
| 1 | `black` | `black --check --diff .` | 7 файлов в `src/` + 5 в `tests/` требуют форматирования; 1 ошибка парсинга (`AccountManager.py`, exit 123) | `17 files would be left unchanged.` | `0` |
| 2 | `flake8` | `flake8 src --extend-ignore=CCR001` | 56 замечаний + `E999` (и ещё 25 скрытых внутри `AccountManager.py`) | 0 замечаний | `0` |
| 3 | `flake8-cognitive-complexity` | `flake8 src --select=CCR001 --max-cognitive-complexity=7` | 4 метода превышают порог 7 (`11`, `8`, `9`, `8`) | 0 замечаний (все методы `<= 7`) | `0` |
| 4 | `pyrefly` | `pyrefly check` (`pyrefly.toml`) | 39 ошибок (18 реальных после снятия `IndentationError`) | 0 ошибок (без `# type: ignore`) | `0` |
| 5 | `vulture` | `vulture src vulture_whitelist.py` | 39 замечаний (мёртвый код + публичный API) + ошибка парсинга `AccountManager.py` | 0 замечаний | `0` |
| 6 | `bandit` | `bandit -r src` | 16 уязвимостей (3 High, 6 Medium, 7 Low; 12 исходно + 4 в `AccountManager.py`) | 0 уязвимостей (`#nosec: 0`) | `0` |
| 7 | `pytest` | `pytest -v` | 4 ошибки сбора (collection error из-за `IndentationError`) | `71 passed` (включая Java-сервер на чистой БД) | `0` |

---

## 2. Критический блокер исходного кода (`IndentationError`)

На исходном проекте файл `src/ru/hse/client/AccountManager.py` содержал синтаксическую ошибку отступа на строке 97:

```python
# ДО (строка 97 без отступа класса, тело с отступом 8 пробелов):
def call_register(self, login: str, password: str) -> OperationResponse:
        assert self.server_auth_data is not None
```

Из-за этого:
- `black` завершался с кодом `123` (`failed to parse source file AST`);
- `flake8` выдавал `E999 IndentationError` и не проверял файл целиком;
- `vulture` и `bandit` пропускали `AccountManager.py` при обходе AST;
- `pyrefly` генерировал 20+ каскадных ошибок `missing-attribute` и `parse-error`;
- `pytest` падал на этапе collection (4 ошибки импорта).

После исправления отступа `def call_register` (4 пробела внутри `class AccountManager`) стали видны все скрытые ошибки внутри `AccountManager.py`, которые подробно разобраны в разделах ниже.

---

## 3. Подробный разбор по шагам цепочки

### Шаг 1. `black` — форматирование кода

**Команда:** `black --check --diff .`

#### Вывод ДО
```text
would reformat src/ru/hse/OperationException.py
would reformat src/ru/hse/IAccountDataSource.py
would reformat src/ru/hse/IAuthorizationSource.py
would reformat src/ru/hse/client/Client.py
would reformat src/ru/hse/Account.py
would reformat src/ru/hse/OperationResponse.py
would reformat src/ru/hse/client/ApiClient.py
error: cannot format src/ru/hse/client/AccountManager.py: cannot use --safe with this file;
failed to parse source file AST: unindent does not match any outer indentation level (<unknown>, line 117)
Oh no! 7 files would be reformatted, 3 files would be left unchanged, 1 file would fail to reformat.
EXIT_CODE=123
```

#### Причины и исправления
- Устранён `IndentationError` в `AccountManager.py`.
- Приведены к единому стилю Black (длина строки 88, двойные кавычки, переводы строк в конце файлов, пустые строки между определениями) все файлы в `src/`, `tests/` и `vulture_whitelist.py`. Проверка `black --check --diff .` охватывает весь репозиторий целиком (что строго сильнее проверки только `src/`).

#### Вывод ПОСЛЕ
```text
All done! ✨ 🍰 ✨
17 files would be left unchanged.
EXIT_CODE=0
```

---

### Шаг 2. `flake8` — стиль и базовые ошибки

**Команда:** `flake8 src --extend-ignore=CCR001`

#### Вывод ДО (исходный + скрытые ошибки `AccountManager.py`)
```text
src/ru/hse/Account.py:1:1: F401 'string' imported but unused
src/ru/hse/Account.py:15:13: F821 undefined name 'random'
src/ru/hse/Account.py:31..88: 9x E501 line too long (> 79 characters), W292 no newline at end of file
src/ru/hse/IAccountDataSource.py: 2x E501, W292
src/ru/hse/IAuthorizationSource.py: W292
src/ru/hse/OperationException.py: W292
src/ru/hse/OperationResponse.py:3:1: F401 'typing.Optional', 'typing.Union' imported but unused
src/ru/hse/OperationResponse.py:5:1: F401 'javaobj' imported but unused
src/ru/hse/OperationResponse.py:9:1: F401 'javaobj.v2.transformers.JavaInt' imported but unused
src/ru/hse/OperationResponse.py:69:82: E203 whitespace before ':'
src/ru/hse/OperationResponse.py:130:1: E305 expected 2 blank lines, 14x E501, W292
src/ru/hse/client/AccountManager.py:117:75: E999 IndentationError
  -- после исправления отступа в AccountManager.py:
  F401 'atexit', 'threading', 'collections', 'typing.Dict' imported but unused
  F811 redefinition of unused 'Lock' from line 3
  E225 missing whitespace around operator (`UNDEFINED_ERROR|`)
  18x E501 line too long (> 79 characters)
src/ru/hse/client/ApiClient.py:1:1: F401 'contextlib.closing' imported but unused
src/ru/hse/client/ApiClient.py:2:1: F401 'urllib.parse.urlencode' imported but unused
src/ru/hse/client/ApiClient.py:31:16: F821 undefined name 'timeout'
src/ru/hse/client/ApiClient.py: E303 too many blank lines, W293 blank line contains whitespace, 8x E501, W292
src/ru/hse/client/Client.py: E501, W292
EXIT_CODE=1
```

#### Разбор и обоснование изменений
1. **Неиспользуемые и дублирующиеся импорты (`F401`, `F811`):** удалены `string`, `javaobj`, `JavaInt`, `atexit`, `threading`, `collections`, дублирующий `from threading import Lock`, `closing`, `urlencode`, а также неиспользуемые импорты из `typing`.
2. **Неопределённые имена (`F821`):**
   - `random` в `Account.__init__`: относился к мёртвому полю `self._private_key`, которое нигде не читалось (и дополнительно нарушало `bandit B311` и `pyrefly`). Удалён вместе с мёртвым кодом.
   - `timeout` в `ApiClient.withdraw` (`if timeout == -999: import time; time.sleep("5")`): явно искусственный нерабочий фрагмент с `NameError` и `TypeError`. Удалён.
3. **Обоснование конфигурации `.flake8`:**
   ```ini
   [flake8]
   max-line-length = 88
   extend-ignore = E203
   ```
   - `max-line-length = 88` необходим для совместимости с `black`, чей стандартный предел длины строки составляет 88 символов (в `flake8` по умолчанию 79, что порождает неустранимый конфликт `E501` с автоформаттером).
   - `extend-ignore = E203` — официальная рекомендация Black/PEP 8 для пробела перед `:` в срезах с арифметикой (`a[i + 1 :]`). Дополнительно, поскольку передача `--extend-ignore=CCR001` в командной строке перезаписывает директиву `extend-ignore` из `.flake8`, в `OperationResponse._parse_response_with_body` вычисление индекса среза вынесено в локальные переменные (`rest_start = sep_index + 1; rest = string[rest_start:]`), благодаря чему `E203` вообще не возникает при любом способе запуска `flake8`.

#### Вывод ПОСЛЕ
```text
(no issues found)
EXIT_CODE=0
```

---

### Шаг 3. `flake8-cognitive-complexity` — когнитивная сложность (`CCR001 <= 7`)

**Команда:** `flake8 src --select=CCR001 --max-cognitive-complexity=7`

#### Вывод ДО
```text
src/ru/hse/Account.py:25:5: CCR001 Cognitive complexity is too high (11 > 7)
src/ru/hse/Account.py:49:5: CCR001 Cognitive complexity is too high (8 > 7)
src/ru/hse/Account.py:69:5: CCR001 Cognitive complexity is too high (9 > 7)
src/ru/hse/OperationResponse.py:56:5: CCR001 Cognitive complexity is too high (8 > 7)
EXIT_CODE=1
```

#### Разбор и обоснование рефакторинга
- **`Account.withdraw` (11 -> 2), `Account.deposit` (8 -> 2), `Account.get_balance` (9 -> 2):**
  Все три метода содержали длинные однотипные цепочки `if / elif` с вложенными проверками `isinstance(response.body, float)`.
  Общая логика разбора ответа вынесена в статический helper `_map_response(response, static_responses, float_codes)` (сложность 4) с декларативным словарём `static_responses` и `frozenset` кодов, допускающих `float`-тело. Все тонкие различия между методами (например, обработка `NO_MONEY` только в `withdraw`, создание `OperationResponse(INCORRECT_SESSION)` в `get_balance` и отсутствие особой ветки для `INCORRECT_SESSION` в `deposit`) сохранены на 100%.
- **`OperationResponse.from_string` (8 -> 3):**
  Удалена недостижимая ветка `elif False: return 42`, а разбор составного формата `code|mode|payload` вынесен в метод `_parse_response_with_body(string, sep_index)` (сложность 4).
- **Дополнительная декомпозиция `AccountManager` и `Client`:**
  В `AccountManager` громоздкие блоки `match/case` с дублированием заменены на проверки принадлежности к `frozenset`-константам и helper-методы `_record_error_response` и `_create_account`; в `Client` — на `_process_new_exceptions` и `_unwrap_balance_response` (снижение сложности с граничных 7 до 2–3).

#### Вывод ПОСЛЕ
```text
(no issues found)
EXIT_CODE=0
```

---

### Шаг 4. `pyrefly` — статический анализ типов

**Команда:** `pyrefly check` (используется исходный `pyrefly.toml` без ослабления правил)

#### Вывод ДО (после устранения `IndentationError` в `AccountManager.py` — 18 ошибок, 1 предупреждение)
```text
ERROR Could not find name `random` [unknown-name] --> src/ru/hse/Account.py:15:13
ERROR Cannot set item in `list[None]` [unsupported-operation] --> src/ru/hse/Account.py:17:13
ERROR Expected a callable, got `str` [not-callable] --> src/ru/hse/OperationResponse.py:103:20
ERROR Instance method `helper_function` must accept the instance as its first positional parameter [bad-function-definition] --> src/ru/hse/OperationResponse.py:114:9
ERROR Argument `str | None` is not assignable to parameter `password` with type `str` in `AccountManager.call_register` [bad-argument-type] --> src/ru/hse/client/AccountManager.py:52:50
ERROR Expected 1 positional argument, got 2 in `OperationException.__init__` [bad-argument-count] --> src/ru/hse/client/AccountManager.py:65:106
ERROR Argument `str | None` is not assignable to parameter `password` with type `str` in `AccountManager.call_login` [bad-argument-type] --> src/ru/hse/client/AccountManager.py:80:47
ERROR Expected 1 positional argument, got 2 in `OperationException.__init__` [bad-argument-count] --> src/ru/hse/client/AccountManager.py:94:106
ERROR Argument `Unknown | None` is not assignable to parameter `active_session` with type `int` in `IAuthorizationSource.logout` [bad-argument-type] --> src/ru/hse/client/AccountManager.py:142:70
ERROR Missing argument `resp` / Unexpected keyword argument `code`, `body` in `OperationException.__init__` --> src/ru/hse/client/AccountManager.py:174
WARN  Cannot find type stubs for module `requests` [untyped-import] --> src/ru/hse/client/ApiClient.py:5:8
ERROR Could not find name `timeout` [unknown-name] --> src/ru/hse/client/ApiClient.py:31:16
ERROR Argument `Literal['5']` is not assignable to `time.sleep` [bad-argument-type] --> src/ru/hse/client/ApiClient.py:33:28
ERROR Class member `ApiClient.deposit` overrides `IAccountDataSource` inconsistently: got `amount`, expected `balance` [bad-override-param-name] --> src/ru/hse/client/ApiClient.py:41:9
ERROR Cannot index into `Collection[OperationException]` [bad-index] (3x) --> src/ru/hse/client/Client.py:23, 40, 58
INFO 18 errors (1 warning)
EXIT_CODE=1
```

#### Разбор и обоснование исправлений (0 директив `# type: ignore`)
| Файл | Ошибка `pyrefly` | Исправление |
|---|---|---|
| `Account.py` | `unknown-name` (`random`), `unsupported-operation` (`list[None]`) | Удалён мёртвый `_private_key` с циклом; добавлены аннотации (`login: str`, `active_session: Optional[int]`, типы всех методов). |
| `OperationResponse.py` | `not-callable` (`return sb()` — реальный баг `TypeError` в `__str__`), `bad-function-definition` (`helper_function`) | Исправлено на `return sb`; удалён мёртвый `helper_function`; статические поля-синглтоны аннотированы как `ClassVar["OperationResponse"]`. |
| `AccountManager.py` | `bad-argument-type` для `hashed: Optional[str]` и `get_active_session(): Optional[int]` | Добавлено явное сужение типов (`if hashed is None: ...`, `session = account.get_active_session(); if session is None: ...`). |
| `AccountManager.py` | `bad-argument-count` / `missing-argument` / `unexpected-keyword` в 3 вызовах `OperationException(...)` | Исправлены 3 реальных бага передачи аргументов: обёрнуто в `OperationException(OperationResponse(OperationResponse.INCORRECT_RESPONSE, response))`. |
| `AccountManager.py` + `Client.py` | 3x `bad-index` при срезе `get_exceptions()[size:]` | Тип возврата `AccountManager.get_exceptions()` уточнён с `Collection[OperationException]` до `List[OperationException]` (метод фактически возвращает `list(...)`, который поддерживает индексацию и срезы). |
| `ApiClient.py` | `unknown-name` (`timeout`), `bad-argument-type` (`time.sleep("5")`), `bad-override-param-name` (`amount` vs `balance`) | Удалён ошибочный блок `timeout == -999`; параметр `amount` в `deposit` переименован в `balance` в соответствии с `IAccountDataSource`; добавлены полные аннотации; в `requirements-dev.txt` добавлен пакет `types-requests`. |
| `Client.py` | Неаннотированный `__init__` и методы | Добавлены точные аннотации (`Union[str, IAuthorizationSource]`, `Optional[IAccountDataSource]`, `Account`, `float`). |

#### Вывод ПОСЛЕ
```text
INFO Checking project configured at `/home/vitaliy/task6/pyrefly.toml`
INFO 0 errors
EXIT_CODE=0
```

---

### Шаг 5. `vulture` — поиск мёртвого кода

**Команда:** `vulture src vulture_whitelist.py`

#### Вывод ДО (`vulture src`, 35 замечаний после снятия `IndentationError`)
```text
src/ru/hse/Account.py:60: unreachable code after 'return' (100% confidence)
src/ru/hse/client/AccountManager.py:1: unused import 'atexit' (90% confidence)
src/ru/hse/client/AccountManager.py:5: unused import 'Dict' (90% confidence)
src/ru/hse/client/ApiClient.py:1: unused import 'closing' (90% confidence)
src/ru/hse/client/ApiClient.py:2: unused import 'urlencode' (90% confidence)
src/ru/hse/client/ApiClient.py:93: unused method 'ping_server' (60% confidence)
src/ru/hse/client/ApiClient.py:96: unused method 'ping' (60% confidence)
src/ru/hse/client/ApiClient.py:96: unused variable 'retry_count' (100% confidence)
src/ru/hse/client/Client.py:7: unused class 'Client' (60% confidence)
src/ru/hse/client/Client.py:16: unused method 'get_account_manager' (60% confidence)
src/ru/hse/IAuthorizationSource.py:19: unused method 'ping' (60% confidence)
src/ru/hse/IAuthorizationSource.py:20: unused variable 'retry_count' (100% confidence)
src/ru/hse/OperationResponse.py:3,5,9: unused imports 'Union', 'javaobj', 'JavaInt'
src/ru/hse/OperationResponse.py:28..37, 130..139: 8x unused class/attribute '*_RESPONSE' / 'NULL_ARGUMENT_EXCEPTION'
src/ru/hse/OperationResponse.py:70: unsatisfiable 'if' condition (100% confidence)
src/ru/hse/OperationResponse.py:114: unused function 'helper_function' (60% confidence)
src/ru/hse/OperationResponse.py:117: unreachable code after 'return' (100% confidence)
EXIT_CODE=3
```

#### Разделение на реальный мёртвый код и обоснованный `vulture_whitelist.py`
1. **Удалено из кода (реальный мёртвый код):**
   - `Account._private_key` (нечитаемое поле + цикл с `random`);
   - `Account.deposit`: недостижимый `return 42` после `return OperationResponse.NOT_LOGGED_RESPONSE`;
   - `OperationResponse.from_string`: заведомо ложная ветка `elif False: return 42`;
   - `OperationResponse.helper_function()` вместе с недостижимым `print(...)` после `return`;
   - `ApiClient.ping_server` (неиспользуемый, с некорректным флагом `ping -1` и уязвимостью `shell=True`);
   - все неиспользуемые импорты (`string`, `atexit`, `Dict`, `closing`, `urlencode`, `Union`, `javaobj`, `JavaInt`);
   - параметр `retry_count` в `ApiClient.ping` и `IAuthorizationSource.ping`: вместо удаления параметра реализован корректный цикл повторных попыток `for _ in range(max(1, retry_count)):` в `ApiClient.ping`, благодаря чему параметр реально используется.
2. **Внесено в `vulture_whitelist.py` (публичный API, не вызываемый внутри самого `src/`):**
   - `IAuthorizationSource.ping` и `ApiClient.ping` — обязательный метод абстрактного интерфейса `IAuthorizationSource` и его реализация;
   - `Client.get_account_manager` — публичный метод-хук, документированный для white-box тестирования;
   - 8 предопределённых констант-экземпляров `OperationResponse` (`ACCOUNT_MANAGER_RESPONSE`, `NO_USER_INCORRECT_PASSWORD_RESPONSE`, `UNDEFINED_ERROR_RESPONSE`, `SUCCEED_RESPONSE`, `NO_MONEY_RESPONSE`, `ENCODING_ERROR_RESPONSE`, `ALREADY_INITIATED_RESPONSE`, `NULL_ARGUMENT_EXCEPTION`) — часть публичного библиотечного контракта класса `OperationResponse` (наряду с `NOT_LOGGED_RESPONSE`, `INCORRECT_SESSION_RESPONSE`, `CONNECTION_ERROR_RESPONSE`, которые используются внутри `Account`).

#### Вывод ПОСЛЕ
```text
(no unused code found)
EXIT_CODE=0
```

---

### Шаг 6. `bandit` — статический анализ безопасности

**Команда:** `bandit -r src` (без фильтрации по уровню серьёзности)

#### Вывод ДО (12 замечаний на исходном коде + 4 в `AccountManager.py` = 16 замечаний: 3 High, 6 Medium, 7 Low)
| Код | Уровень | Файл и строка | Проблема | Способ устранения (без `# nosec`) |
|---|---|---|---|---|
| `B311` | Low | `Account.py:15` | `random.Random` (некриптографический PRNG) | Удалён вместе с мёртвым полем `_private_key`. |
| `B403` | Low | `OperationResponse.py:2` | `import pickle` (CWE-502, небезопасная сериализация) | `pickle.dumps` в `_response_to_string` заменён на безопасный `json.dumps(obj).encode("utf-8")`. |
| `B110` | Low | `OperationResponse.py:76` | `except (ValueError, Exception): pass` (потенциальное скрытие ошибок) | Заменено на явный перехват `except (ValueError, RuntimeError): return OperationResponse(cls.UNDEFINED_ERROR, string)`. |
| `B107` | Low | `AccountManager.py:29` | `password: str = ""` (похоже на захардкоженный пароль по умолчанию) | Сигнатура изменена на `password: Optional[str] = None` с сохранением семантики (`""` и `None` одинаково возвращают `None`). |
| `B101` (3x) | Low | `AccountManager.py:98, 118, 139` | `assert self.server_auth_data is not None` (удаляется при запуске с `-O`) | Заменено на явную проверку `if self.server_auth_data is None: return OperationResponse(code=OperationResponse.UNDEFINED_ERROR)`. |
| `B404` | Low | `ApiClient.py:4` | `import subprocess` | Полностью удалён импорт `subprocess`. |
| `B602` (2x) | **High** | `ApiClient.py:94, 97` | `subprocess.Popen(f"ping ... {host}", shell=True)` — **OS Command Injection (CWE-78)** | `ping_server` удалён как мёртвый код; `ping` переписан без запуска shell/процессов через `socket.getaddrinfo(host, None)` с учётом `retry_count`. |
| `B501` | **High** | `ApiClient.py:53` | `requests.post(..., verify=False)` — отключение проверки TLS-сертификатов (CWE-295) | Удалён параметр `verify=False` (включена стандартная проверка сертификатов). |
| `B113` (6x) | **Medium** | `ApiClient.py:25, 49, 69, 81, 105, 125` | Вызовы `requests.post` без `timeout` (риск зависания, CWE-400) | Вынесено в единый метод `_post(endpoint, payload)` с `timeout=self.DEFAULT_TIMEOUT` (`10` сек). |

#### Вывод ПОСЛЕ
```text
Test results:
	No issues identified.

Code scanned:
	Total lines of code: 645
	Total lines skipped (#nosec): 0
Run metrics:
	Total issues (by severity):
		Undefined: 0 | Low: 0 | Medium: 0 | High: 0
EXIT_CODE=0
```

---

### Шаг 7. Тестирование (`pytest`) и найденный баг нулевой сессии (`session_id = 0`)

После исправления статических замечаний первый прогон `pytest -v` на **чистой БД HSQLDB** (как при каждом запуске GitHub Actions) показал `70 passed, 1 failed`:

```text
FAILED tests/ru/hse/client/TestServerClientSystem.py::TestServerClientSystem::test_client_register_success
Captured stdout: INCORRECT RESPONCE[SUCCEED[0]]
```

**Причина (артефакт портирования из Java в Python):**
На чистой БД `HomeTask04Java.jar` присваивает первому зарегистрированному пользователю идентификатор сессии `0` (`java.lang.Long(0)`). В Java проверка `answer != null` для `0L` истинна, а в Python булевы проверки на truthiness считают `0` ложным (`False`):
1. `AccountManager.call_register`: `if answer and isinstance(answer, int):` отклонял `answer == 0` как `INCORRECT_RESPONSE`. Исправлено на `if isinstance(answer, int) and not isinstance(answer, bool):`.
2. `AccountManager.call_logout`: `if not session:` отклонял `session == 0` как `NOT_LOGGED`. Исправлено на `if session is None:`.
3. `TestServerClientSystem.py` (строки 81, 97): `assert account.active_session` падал при `active_session == 0`. Исправлено на `assert account.active_session is not None`.

После этого исправления повторный запуск на чистой БД даёт **`71 passed` (exit code 0)**.

Дополнительно при первом запуске CI на `ubuntu-latest` была выявлена гонка старта в `TestServerClientSystem._wait_port`: `HomeTask04Java.jar` (`ApiServer.<init>`) сначала вызывает `Javalin.start(7000)` (открывая TCP-порт), и лишь затем регистрирует маршруты `/`, `/register`, `/login` и др., из-за чего проверка только TCP-порта приводила к `404 Not Found`. Функция `_wait_port` доработана до ожидания ответа `HTTP 200` на `GET http://127.0.0.1:7000/` с завершением регистрации маршрутов.

---

## 4. Дополнительный анализ `tests/` (`vulture` и `bandit`)

### 4.1. Результаты `vulture tests` (117 замечаний)

| Категория / символ | Кол-во | Классификация | Пояснение |
|---|---:|---|---|
| `unused attribute 'return_value'` | 78 | **Ложное срабатывание** | Служебный атрибут моков `unittest.mock.MagicMock` / `create_autospec`, читается внутри библиотеки `unittest.mock` при вызове мока. |
| `unused attribute 'side_effect'` | 5 | **Ложное срабатывание** | Служебный атрибут `unittest.mock` для задания последовательности возвращаемых значений/исключений. |
| `unused method 'server_for_tests'` | 1 | **Ложное срабатывание** | Фикстура `@pytest.fixture(scope="module", autouse=True)` в `TestServerClientSystem.py`, вызывается автоматически движком `pytest`. |
| `unused variable 'encoded_password'` | 28 | **Реальный мёртвый код** | Локальные переменные вычисляются (`AccountManager.get_encoded_password(...)`), но нигде не передаются в моки и не проверяются в `assert` (наследие Java-тестов с Mockito `when(auth.login(login, encodedPassword))`). |
| `unused variable 'encodedIncorrect'` | 3 | **Реальный мёртвый код** | Аналогично: вычисляется в `TestServerlessAccountManagerAuth.py`, но не используется. |
| `unused variable 'manager'` | 1 | **Реальный мёртвый код** | `manager = None` в `TestServerlessAccountManagerAuth.py:282` (перенос объявления из Java до блока `try`). |
| `unused attribute 'activeSession'` | 1 | **Реальный мёртвый код / баг теста** | В `TestServerlessClientIntegrationAuth.py:183` написано `a.activeSession = session_id` (camelCase из Java) вместо `a.active_session = session_id`. Создаётся неиспользуемый динамический атрибут, а реальное поле `a.active_session` остаётся `None` (тест проходил только потому, что `logout` раньше отсекал незарегистрированный локально аккаунт). |

**Итого по `vulture tests`:** 84 ложных срабатывания (моки и фикстура pytest) и **33 реальных случая мёртвого кода** (включая обнаруженный дефект `activeSession` в тесте).

### 4.2. Результаты `bandit -r tests` (182 замечания, все уровня `LOW`)

| Код `bandit` | Кол-во | Файлы | Классификация | Пояснение |
|---|---:|---|---|---|
| `B101` (`assert_used`) | 142 | Все 5 тестовых файлов | **Ложное срабатывание для тестов** | `assert` — стандартный механизм проверок в `pytest`; предупреждение `B101` актуально только для production-кода (где `python -O` отключает `assert`). |
| `B105` (`hardcoded_password_string`) | 33 | `TestServerless*.py` | **Ложное срабатывание для тестов** | Тестовые фиктивные строки `"somePassword"` и `"wrongPassword"` не являются реальными секретами или учётными данными. |
| `B110` (`try_except_pass`) | 2 | `TestServerClientSystem.py:52, 64` | **Условно допустимо (cleanup фикстуры)** | Безопасное игнорирование ошибок при остановке/завершении фонового Java-процесса в teardown-части фикстуры. |
| `B311` (`random.randint`) | 2 | `TestServerClientSystem.py:72, 86` | **Ложное срабатывание для тестов** | `randint(0, 2000)` используется лишь для рандомизации тестовых логинов (`loginRegisterCorrect_<N>`), а не в криптографических целях. |
| `B404`, `B603`, `B607` (`subprocess.Popen`) | 3 (по 1) | `TestServerClientSystem.py:5, 35` | **Ложное срабатывание для тестов** | Запуск локального тестового сервера `Popen(["java", "-jar", jar_path.name], ...)` без `shell=True` и с контролируемыми аргументами (не внешним пользовательским вводом). |

---

## 5. Автоматизация в GitHub Actions

Workflow `.github/workflows/static-analysis.yml`:
- Запускается автоматически на событиях `push` и `pull_request`.
- Устанавливает Python 3.12 (`actions/setup-python@v5`), Temurin JDK 17 (`actions/setup-java@v4`), зависимости проекта (`requirements.txt`) и инструменты анализа (`requirements-dev.txt`).
- Последовательно выполняет все 6 проверок в порядке Приложения 1 + `pytest -v` с `set -eo pipefail` (без `|| true` и `continue-on-error: true`).
- Записывает консольный вывод каждого шага в структурированный Markdown-отчёт `reports/static-analysis-report.md`, публикует его в `$GITHUB_STEP_SUMMARY` и загружает как артефакт `static-analysis-report` через `actions/upload-artifact@v4`.
- Повторный последовательный прогон всех шагов после внесения финальных правок подтверждает, что ранние шаги (`black`, `flake8`, `CCR001`, `pyrefly`, `vulture`) не ломаются после правок поздних шагов (`bandit`, `pytest`).

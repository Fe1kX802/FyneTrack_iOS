# FyneTrack — техническая документация / Technical documentation

**Версия документа / Document version:** 1.0  
**Языки / Languages:** Русский и English  
**Назначение / Purpose:** описание фактической структуры и поведения проекта для сопровождения, передачи покупателю и дальнейшей разработки.

---

# Часть I. Русский

## 1. Назначение приложения

FyneTrack — нативное приложение для iOS, написанное на Swift и SwiftUI. Оно предназначено для планирования ожидаемых расходов, фиксации фактически совершённых расходов, просмотра статистики и формирования текстовых финансовых отчётов с использованием локальной языковой модели.

Приложение рассчитано на локальную работу. Основные данные сохраняются на устройстве в `UserDefaults` в виде JSON. Подключение к сети требуется для загрузки файла языковой модели; обычное ведение расходов и просмотр сохранённых данных не требуют постоянного сетевого соединения.

Текущая версия содержит архитектурный контракт для будущей синхронизации, но не содержит рабочего CloudKit-провайдера. Наличие `SyncArchitecture.swift` само по себе не означает, что устройства уже обмениваются данными.

## 2. Технологический стек

- **Swift** — язык приложения.
- **SwiftUI** — интерфейс, навигационные состояния, анимации и системные компоненты.
- **DistortionWavesKit** — нативные Metal/SwiftUI distortion-wave переходы (MIT, iOS 17+), закреплённый upstream revision.
- **Foundation** — даты, JSON-кодирование, форматирование чисел и работа с файловой системой.
- **UserDefaults** — локальное сохранение расходов и настроек.
- **UserNotifications** — локальные напоминания.
- **URLSession** — загрузка файла языковой модели.
- **CryptoKit** — проверка SHA-256 загруженной модели.
- **llama.cpp / llama.swift** — локальный запуск GGUF-модели.
- **Qwen3-0.6B Q8_0** — используемая языковая модель.

Конкретные версии зависимостей и параметры сборки определяются Xcode project и подключёнными пакетами. Перед выпуском следует зафиксировать версии зависимостей и проверить сборку на целевой версии Xcode.

## 3. Структура исходного кода

### `FyneTrackApp.swift`
Точка входа SwiftUI-приложения. Создаёт корневой интерфейс и предоставляет общее состояние хранилища через environment.

### `Models.swift`
Содержит основные типы данных и перечисления:
- `Expense` — запись расхода;
- `ExpenseCategory` — категория;
- `AppSettings` — пользовательские настройки;
- `AppTheme` — режим светлой/тёмной темы;
- `GradientPreset` — палитра фона;
- `AppCurrency` — выбранная валюта отображения;
- `ExpenseSort` — порядок сортировки;
- `NotificationPriority` — фильтр важности уведомлений;
- `ExpenseEntrySource` — ручное или автоматическое происхождение записи;
- `PremiumAccessPolicy` — проверка локального debug-переопределения и подтверждённого entitlement.

`Expense` хранит сумму в `amountCents` — целочисленном количестве сотых долей выбранной валюты. Такой способ хранения исключает ошибки двоичной арифметики с плавающей точкой при сложении денежных сумм. Для всех валют, доступных в текущем интерфейсе, приложение использует две дробные позиции.

### `AppStore.swift`
Центральный слой состояния и локального хранения:
- содержит опубликованные массивы ожидаемых и фактических расходов;
- хранит настройки приложения;
- добавляет, обновляет и удаляет записи;
- сериализует массивы в JSON и записывает их в `UserDefaults`;
- восстанавливает данные при запуске;
- обновляет локальные уведомления после изменения ожидаемых расходов;
- предоставляет вычисляемый флаг Premium-доступа.

Сейчас данные ожидаемых и фактических расходов хранятся отдельно под ключами `FyneTrack.expenses.v1` и `FyneTrack.actualExpenses.v1`. Настройки хранятся под `FyneTrack.settings.v1`.

При дальнейшем развитии хранилища рекомендуется перейти на отдельный persistence-слой с атомарной записью, резервными копиями и явной диагностикой ошибок декодирования. Нельзя молча перезаписывать повреждённые данные пустым массивом.

### `ContentView.swift`
Главный экран приложения:
- показывает ожидаемые или фактические расходы;
- рассчитывает отображаемую сумму;
- отображает список записей;
- применяет фильтры и сортировку;
- открывает панели аналитики и добавления записи с помощью краевых жестов;
- переключает режим ожидаемых/фактических расходов горизонтальным жестом;
- управляет показом редактора и боковых панелей.

Краевые жесты являются частью основного управления и больше не имеют пользовательского переключателя отключения. Проверки состояния панели и модального окна предотвращают конкурирующее открытие нескольких экранов.

### `ExpenseEditorView.swift`
Экран создания и редактирования расхода. Получает введённую пользователем сумму, преобразует её в целое количество сотых долей валюты и передаёт готовую модель в `AppStore`.

### `SettingsView.swift`
Настройки внешнего вида, темы, категорий, валюты, банковского переключателя и уведомлений. Изменения передаются в `AppStore`, который сохраняет их.

Выбор валюты меняет формат отображения денежных значений. Он **не выполняет обмен валют и не пересчитывает уже сохранённые суммы**. Например, если пользователь переключает RUB на EUR, число `100.00` останется `100.00`, но будет показано в евро. Для настоящей конвертации потребуется отдельный механизм с курсами, датой курса и сохранением исходной валюты каждой операции.

### `Theme.swift`
Общие визуальные элементы, палитры и `MoneyFormatter`. Форматтер использует выбранный код валюты и локаль `ru_RU`, чтобы суммы единообразно отображались на главном экране, в списках и отчётах.

### `FiltersView.swift`
Интерфейс фильтрации расходов.

### `WaveModeSelector.swift`
Кастомный переключатель «Статистика / Нейроотчёт». Использует DistortionWavesKit для кругового перехода с цветным wave, частицами, свечением и хроматическим смещением. Внутренние поверхности селектора непрозрачные и не используют Material, поскольку shader не может корректно захватывать UIKit-backed материалы.

### `ReportView.swift`
Статистический и текстовый отчёты:
- выбирает календарный месяц;
- сопоставляет ожидаемые и фактические расходы за сопоставимый период;
- группирует записи по категориям;
- вычисляет отклонение как `фактические расходы − ожидаемые расходы`;
- показывает экономию и превышение плана;
- формирует статистический экран;
- предоставляет экран нейроотчёта для Premium-доступа.

Для текущего незавершённого месяца сравнение ограничивается датами, которые уже наступили. Это предотвращает сравнение фактических расходов за часть месяца с полным месячным планом.

### `QwenAIService.swift`
Управляет загрузкой и запуском локальной модели:
1. проверяет наличие файла модели;
2. загружает модель при необходимости;
3. проверяет контрольную сумму SHA-256;
4. подготавливает структурированные финансовые данные, рассчитанные приложением;
5. передаёт данные модели вместе с системным промптом;
6. выполняет локальную генерацию текста;
7. разбирает результат и возвращает структуру отчёта.

Модель не должна самостоятельно вычислять суммы или менять статусы категорий. Денежные суммы, разницы, сортировка и классификация рассчитываются кодом Swift. Модель отвечает за формулировки, пояснения и рекомендации на основе подготовленного JSON.

В JSON передаётся выбранный код валюты в `currency` и `money_unit`. Числовые значения представлены в основных единицах валюты; они не являются обменными курсами.

### `Resources/FinancialAnalystPrompt.txt`
Системная инструкция для модели. Ограничивает источник данных, задаёт математические правила, структуру отчёта, стиль ответа и поведение для незавершённого месяца.

### `NotificationManager.swift`
Планирует и отменяет локальные уведомления на основе ожидаемых расходов и настроек уведомлений. Разрешение на уведомления запрашивается у пользователя через системный механизм iOS.

### `IconManager.swift`
Содержит логику выбора подготовленного варианта иконки приложения.

### `AppStore.swift` и Premium
`hasVerifiedPremiumEntitlement` по умолчанию не считается активным на основании локальных настроек. В Debug-сборке может использоваться тестовое переопределение. Реальная продажа подписки требует StoreKit, проверки подписанной транзакции и вызова `applyVerifiedPremiumEntitlement` только после проверки. В текущем проекте полноценная покупка StoreKit не реализована.

### `SyncArchitecture.swift`
Независимый от CloudKit контракт будущей синхронизации:
- `SyncChange` — изменение сущности с устойчивым идентификатором;
- `SyncEntityKind` — тип записи: ожидаемый или фактический расход;
- `SyncCursor` — курсор получения изменений;
- `SyncAvailability` — состояние доступности синхронизации;
- `SyncBatch` — пакет изменений;
- `ExpenseSyncProvider` — протокол провайдера;
- `SyncConflictPolicy` — детерминированный выбор версии;
- `SyncPayloadCodec` — кодирование и декодирование полезной нагрузки.

Удаление представляется tombstone-записью (`isDeleted`), чтобы удалённый объект не был восстановлен с другого устройства. Сейчас это только контракт и набор типов: сетевой обмен, CloudKit-запросы, подписки на изменения, очередь отправки, миграция схемы и интеграция с `AppStore` ещё не реализованы.

## 4. Модель данных

### Расход `Expense`

| Поле | Тип | Назначение |
|---|---|---|
| `id` | UUID | Уникальный идентификатор |
| `title` | String | Название |
| `amountCents` | Int64 | Сумма в сотых долях валюты |
| `nextPaymentDate` | Date? | Дата следующего платежа |
| `importance` | Int | Важность, ограниченная диапазоном 1–3 |
| `category` | ExpenseCategory | Категория |
| `createdAt` | Date | Дата создания |
| `source` | ExpenseEntrySource | Ручное или автоматическое добавление |
| `bankTransactionID` | String? | Идентификатор банковской операции для будущей дедупликации |

### Настройки `AppSettings`

Настройки содержат цветовую палитру, режим иконки, разрешение уведомлений, количество дней до уведомления, приоритет уведомлений, тему, валюту, debug-флаг Premium, переключатель банковского подключения и список пользовательских категорий.

Старые JSON-настройки декодируются с безопасными значениями по умолчанию для новых полей. Поэтому добавление поля валюты не должно требовать удаления существующих пользовательских настроек.

## 5. Денежные значения и валюта

Сумма вводится как десятичное число, после чего `MoneyFormatter.cents(from:)`:
1. удаляет пробелы-разделители;
2. заменяет десятичную запятую точкой;
3. разбирает значение через `Decimal`;
4. умножает на 100;
5. округляет до целого;
6. проверяет переполнение `Int64` и положительность значения.

В хранилище не записывается символ валюты — только целое число. Код выбранной валюты хранится в настройках и дублируется в `UserDefaults` под ключом `FyneTrack.currencyCode` для доступа общему форматтеру и генератору отчётов.

Доступные валюты: RUB, USD, EUR, GBP, KZT, BYN, TRY, CNY, AED, CHF, CAD, AUD, PLN и UAH.

**Ограничение:** в текущей реализации валюта одна на всё приложение. Если пользователь меняет валюту, старые расходы не конвертируются и начинают отображаться с новым обозначением. Для коммерческого мультивалютного сценария правильнее хранить `currencyCode` отдельно у каждой операции, а для отчёта требовать единую валюту или выполнять конвертацию по явно выбранному курсу и дате.

## 6. Основные пользовательские сценарии

### Добавление ожидаемого расхода
Пользователь открывает редактор, вводит название, сумму, категорию, важность и необязательную дату. Редактор преобразует сумму в целое значение, после чего `AppStore` добавляет запись в массив ожидаемых расходов, сохраняет JSON и обновляет уведомления.

### Добавление фактического расхода
Запись сохраняется в отдельном массиве фактических расходов. Она не смешивается с ожидаемыми расходами на уровне хранения. Поле `source` позволяет отличить ручную запись от будущего банковского импорта.

### Аналитика
Статистика строится на данных двух массивов. Для сравнения используются даты выбранного календарного месяца. Положительная разница означает, что факт выше плана; отрицательная — что факт ниже плана.

### Нейроотчёт
Приложение сначала рассчитывает статистику, затем сериализует её в JSON и передаёт локальной модели. Результат модели должен рассматриваться как текстовая интерпретация, а не как источник финансовых данных.

### Уведомления
Планирование уведомлений зависит от разрешения iOS, включённого параметра уведомлений, дней до платежа и выбранного приоритета важности.

## 7. Обработка ошибок и известные ограничения

Перед передачей проекта в коммерческую разработку следует отдельно закрыть следующие вопросы:

1. **Надёжность хранения.** Сейчас ошибки JSON-декодирования и кодирования обрабатываются упрощённо. Нужны журналирование, резервная копия повреждённого файла/данных и понятное сообщение, а не молчаливое отображение пустого списка.
2. **CloudKit.** Реального провайдера нет. Нужны CloudKit container, entitlements, capability, обработка состояния iCloud-аккаунта, очереди повторных отправок, курсоры, конфликты и тесты на нескольких устройствах.
3. **Конфликты синхронизации.** Политика в `SyncConflictPolicy` — базовое детерминированное правило. Для промышленной версии нужно определить семантику одновременного редактирования, удаления и восстановления, а также хранение истории.
4. **Premium.** Необходимо реализовать StoreKit 2, восстановление покупок, обработку отмены/истечения и проверку entitlement.
5. **Банковская интеграция.** Переключатель и поля источника записи являются подготовкой интерфейса/модели, а не подключением к банку. Нужны провайдер, согласие пользователя, безопасное хранение токенов и дедупликация.
6. **Мультивалютность.** Текущий выбор валюты — формат отображения одной общей суммы, без конвертации и без валюты на уровне каждой операции.
7. **Тестирование.** Нужны XCTest для сериализации, миграции настроек, денежного парсинга, суммирования, месячных границ, конфликтов синхронизации и доступа Premium.
8. **Доступность.** Следует проверить Dynamic Type, VoiceOver, контраст, большие суммы, локализации и компактные размеры экранов.
9. **Сборка.** Перед релизом необходима реальная сборка в Xcode на поддерживаемых версиях iOS, проверка архивирования и установка на физическое устройство.

## 8. Рекомендации следующему разработчику

Рекомендуемый порядок развития:
1. Вынести сохранение данных в отдельный `ExpenseRepository`.
2. Добавить тесты и безопасные миграции локальных данных.
3. Реализовать `CloudKitExpenseSyncProvider`, не помещая CloudKit API в SwiftUI Views.
4. Добавить очередь локальных изменений и синхронизацию после восстановления сети.
5. Определить схему CloudKit, tombstone retention и правила конфликтов.
6. Вынести общие модели и бизнес-логику в отдельный Swift Package, если планируется полноценная macOS-версия.
7. Создать macOS target с отдельным интерфейсом, но общими моделями, хранилищем и синхронизацией.
8. Реализовать StoreKit 2 и банковскую интеграцию отдельными слоями.

---

# Part II. English

## 1. Application overview

FyneTrack is a native iOS application built with Swift and SwiftUI. It is designed to plan expected expenses, record actual expenses, review statistics, and generate written financial reports using an on-device language model.

The app is designed to work locally. Core data is stored on the device in JSON form through `UserDefaults`. Network access is required to download the language-model file; routine expense tracking and viewing previously saved data do not require a permanent network connection.

The current source tree includes a future synchronization contract, but it does not include a working CloudKit provider. The presence of `SyncArchitecture.swift` does not mean that devices currently synchronize their data.

## 2. Technology stack

- **Swift** — application language.
- **SwiftUI** — UI, navigation state, animations, and system components.
- **DistortionWavesKit** — native Metal/SwiftUI distortion-wave transitions (MIT, iOS 17+), pinned to an upstream revision.
- **Foundation** — dates, JSON coding, number formatting, and file operations.
- **UserDefaults** — local persistence for expenses and settings.
- **UserNotifications** — local reminders.
- **URLSession** — language-model download.
- **CryptoKit** — SHA-256 verification of the downloaded model.
- **llama.cpp / llama.swift** — local GGUF inference.
- **Qwen3-0.6B Q8_0** — language model used by the report feature.

Dependency versions and build settings are defined by the Xcode project and linked packages. Before release, dependency versions should be pinned and the project should be built using the intended Xcode version.

## 3. Source-code structure

### `FyneTrackApp.swift`
SwiftUI application entry point. It creates the root interface and injects the shared store into the environment.

### `Models.swift`
Defines the main data models and enums:
- `Expense` — an expense record;
- `ExpenseCategory` — a category;
- `AppSettings` — user preferences;
- `AppTheme` — light/dark appearance mode;
- `GradientPreset` — background palette;
- `AppCurrency` — selected display currency;
- `ExpenseSort` — sorting order;
- `NotificationPriority` — notification importance filter;
- `ExpenseEntrySource` — manual or automatic record origin;
- `PremiumAccessPolicy` — verified entitlement and local debug-override policy.

`Expense` stores its amount in `amountCents`, an integer count of hundredths of the selected currency. Integer storage avoids binary floating-point rounding errors when adding monetary values. Every currency currently offered by the UI is handled with two fractional digits.

### `AppStore.swift`
The central state and local-persistence layer:
- publishes expected and actual expense arrays;
- owns application settings;
- creates, updates, and deletes records;
- serializes arrays as JSON and stores them in `UserDefaults`;
- restores data at launch;
- refreshes local notifications after expected expenses change;
- exposes the effective Premium-access flag.

Expected and actual expenses are stored separately under `FyneTrack.expenses.v1` and `FyneTrack.actualExpenses.v1`. Settings are stored under `FyneTrack.settings.v1`.

For production, the persistence layer should be moved behind a dedicated repository abstraction with atomic writes, backups, and explicit decoding diagnostics. Corrupted data must not be silently replaced with an empty collection.

### `ContentView.swift`
The main application screen:
- displays expected or actual expenses;
- calculates the displayed total;
- renders the expense list;
- applies filters and sorting;
- opens analytics and the expense editor using edge gestures;
- switches between expected and actual modes using a horizontal gesture;
- manages editor and side-panel presentation.

Edge gestures are part of the primary interaction model and no longer have a user-facing disable switch. Panel and modal-state guards prevent competing screens from opening simultaneously.

### `ExpenseEditorView.swift`
Creates and edits expense records. It parses the entered amount, converts it to an integer count of currency hundredths, and passes the resulting model to `AppStore`.

### `SettingsView.swift`
Contains appearance, theme, category, currency, bank-connection, and notification settings. Changes are passed to `AppStore` and persisted there.

Changing the selected currency changes the formatting and currency label only. It does **not** perform foreign-exchange conversion or recalculate existing values. For example, switching from RUB to EUR leaves a numeric value of `100.00` unchanged and displays it with the euro currency. Real conversion would require exchange rates, rate timestamps, and per-transaction source-currency storage.

### `Theme.swift`
Contains shared visual components, palettes, and `MoneyFormatter`. The formatter uses the selected currency code and the `ru_RU` locale to keep amounts consistent across the main screen, lists, and reports.

### `FiltersView.swift`
Implements expense filtering UI.

### `WaveModeSelector.swift`
The custom Statistics / Neuro Report selector. It uses DistortionWavesKit for a circular transition with a colorful wave, particles, edge glow, and chromatic aberration. Its internal surfaces are opaque and avoid SwiftUI Material because the shader cannot correctly capture UIKit-backed materials.

### `ReportView.swift`
Implements statistical and text reports:
- selects a calendar month;
- compares expected and actual expenses for a comparable period;
- groups records by category;
- calculates deviation as `actual expenses − expected expenses`;
- identifies savings and overspending against the plan;
- renders the statistics screen;
- exposes the AI-report screen when Premium access is available.

For the current, unfinished month, comparison is limited to dates that have already occurred. This avoids comparing actual expenses for part of a month against the full monthly plan.

### `QwenAIService.swift`
Manages the local model lifecycle:
1. checks whether the model file exists;
2. downloads it when necessary;
3. verifies its SHA-256 checksum;
4. prepares structured financial data calculated by the app;
5. sends that data to the model together with the system prompt;
6. runs local inference;
7. parses and returns the generated report structure.

The model must not independently calculate totals or change category statuses. Monetary totals, differences, sorting, and classification are calculated by Swift code. The model is responsible for wording, explanations, and recommendations based on the prepared JSON.

The selected currency code is passed in the `currency` and `money_unit` fields. Numeric values are expressed in major currency units; they are not exchange rates.

### `Resources/FinancialAnalystPrompt.txt`
System instructions for the model. They constrain the data source, define the arithmetic rules, specify the report structure and writing style, and describe how to handle an unfinished month.

### `NotificationManager.swift`
Schedules and cancels local notifications based on expected expenses and notification settings. Authorization is requested through the iOS notification permission flow.

### `IconManager.swift`
Contains the logic for selecting a prepared application-icon variant.

### Premium and `AppStore.swift`
`hasVerifiedPremiumEntitlement` is not activated from a local preference. A Debug build may use a testing override. Real subscriptions require StoreKit, verification of the signed transaction, and calling `applyVerifiedPremiumEntitlement` only after successful verification. Full StoreKit purchasing is not implemented in the current project.

### `SyncArchitecture.swift`
A CloudKit-independent contract for future synchronization:
- `SyncChange` — a change envelope with a stable identifier;
- `SyncEntityKind` — expected or actual expense;
- `SyncCursor` — change-fetch cursor;
- `SyncAvailability` — synchronization availability state;
- `SyncBatch` — a batch of changes;
- `ExpenseSyncProvider` — provider protocol;
- `SyncConflictPolicy` — deterministic version selection;
- `SyncPayloadCodec` — payload encoding and decoding.

Deletion is represented by a tombstone (`isDeleted`) so that a deleted object is not recreated by another device. This is currently a contract and a set of types only: network exchange, CloudKit queries, change subscriptions, outbound queue, schema migration, and `AppStore` integration have not been implemented.

## 4. Data model

### `Expense`

| Field | Type | Purpose |
|---|---|---|
| `id` | UUID | Stable unique identifier |
| `title` | String | Expense title |
| `amountCents` | Int64 | Amount in hundredths of the currency |
| `nextPaymentDate` | Date? | Next payment date |
| `importance` | Int | Importance, clamped to 1–3 |
| `category` | ExpenseCategory | Category |
| `createdAt` | Date | Creation timestamp |
| `source` | ExpenseEntrySource | Manual or automatic origin |
| `bankTransactionID` | String? | Future bank-transaction deduplication key |

### `AppSettings`

Settings include the color palette, icon mode, notification permission preference, days-before-payment value, notification priority, appearance mode, currency, Premium debug flag, bank-connection preference, and custom categories.

Older JSON settings are decoded with safe defaults for newly introduced fields. Adding the currency property therefore does not require users to erase their existing settings.

## 5. Monetary values and currency

The entered amount is parsed by `MoneyFormatter.cents(from:)`:
1. removes grouping spaces;
2. converts a decimal comma to a decimal point;
3. parses the value using `Decimal`;
4. multiplies it by 100;
5. rounds to an integer;
6. checks `Int64` overflow and requires a positive value.

The currency symbol is not stored with each expense; only the integer amount is stored. The selected currency code is part of settings and is also mirrored to `UserDefaults` under `FyneTrack.currencyCode` so the shared formatter and report generator can access it.

Available currencies: RUB, USD, EUR, GBP, KZT, BYN, TRY, CNY, AED, CHF, CAD, AUD, PLN, and UAH.

**Limitation:** the current implementation has one currency setting for the entire application. Changing it does not convert historical expenses; it changes the currency label used to display them. A production multi-currency implementation should store `currencyCode` on every transaction and either require a common report currency or convert using an explicitly selected rate and date.

## 6. Main user flows

### Creating an expected expense
The user opens the editor, enters a title, amount, category, importance, and optional date. The editor converts the amount to an integer value. `AppStore` appends the record to the expected-expense array, persists the JSON, and refreshes notifications.

### Recording an actual expense
The record is stored in a separate actual-expense array. It is not mixed with expected expenses in persistence. The `source` property distinguishes manual records from future bank imports.

### Analytics
Statistics are calculated from the two arrays. The selected calendar month defines the comparison period. A positive difference means actual expenses are above the plan; a negative difference means actual expenses are below the plan.

### AI report
The app calculates the statistics first, serializes them to JSON, and then passes the payload to the local model. Model output is a textual interpretation, not a source of financial facts.

### Notifications
Notification scheduling depends on iOS authorization, the app's notification setting, the number of days before payment, and the selected importance priority.

## 7. Error handling and known limitations

The following items should be addressed before commercial handover:

1. **Persistence reliability.** JSON encoding and decoding errors are currently handled in a simplified way. Add logging, backup of corrupted data, and a clear recovery message instead of silently showing an empty list.
2. **CloudKit.** No working provider exists. Implement the CloudKit container, entitlements, capability, iCloud-account availability handling, retry queues, cursors, conflict resolution, and multi-device tests.
3. **Sync conflicts.** `SyncConflictPolicy` is a basic deterministic rule. Production behavior must define concurrent edits, deletion and restoration semantics, and history retention.
4. **Premium.** Implement StoreKit 2, purchase restoration, expiration/cancellation handling, and entitlement verification.
5. **Bank integration.** The toggle and source fields are preparation, not a bank connection. A provider, user consent, secure token storage, and transaction deduplication are still required.
6. **Multi-currency.** The current currency selector changes display formatting only; there is no conversion and no per-transaction currency.
7. **Testing.** Add XCTest coverage for serialization, settings migration, monetary parsing, totals, month boundaries, sync conflicts, and Premium access.
8. **Accessibility.** Validate Dynamic Type, VoiceOver, contrast, large amounts, localization, and compact screen sizes.
9. **Build verification.** Before release, build and archive in Xcode using supported iOS deployment targets, then install and test on a physical device.

## 8. Recommended next steps for the next developer

Recommended implementation order:
1. Move persistence behind a dedicated `ExpenseRepository`.
2. Add tests and safe local-data migrations.
3. Implement `CloudKitExpenseSyncProvider` without putting CloudKit APIs in SwiftUI views.
4. Add a durable local change queue and retry synchronization after connectivity returns.
5. Define the CloudKit schema, tombstone retention, and conflict rules.
6. Move shared models and business logic into a Swift Package if a full macOS version is planned.
7. Create a macOS target with a platform-specific UI and shared models, persistence, and synchronization.
8. Implement StoreKit 2 and bank integration as separate layers.

---

## Scope note / Примечание об объёме

This document describes the source code and behavior present in the supplied archive, plus explicitly identified recommendations. Items described as future work are not implemented features.  
Документ описывает код и поведение, присутствующие в предоставленном архиве, а также отдельно помеченные рекомендации. Возможности, обозначенные как будущая работа, не являются реализованными функциями.

# FyneTrack iOS — Project Context

> Главная техническая память iOS-проекта. Перед каждой задачей сверяй её с актуальным кодом. Если документация и исходники расходятся, исходники являются source of truth; исправь документацию после проверки. Исторические ошибки ниже не означают, что они присутствуют в текущем commit.

## 1. Идентификация и состояние

- Репозиторий: `Fe1kX802/FyneTrack_iOS`.
- Основная ветка: `main`.
- Нативное приложение iOS на Swift + SwiftUI; WebView нет.
- Deployment target по текущей документации: iOS 17.0+. **Проверить фактическое значение в распакованном Xcode project**, не считать документацию доказательством.
- Entry point: `FyneTrack/FyneTrackApp.swift`.
- Центральное состояние: `AppStore`, создаётся как StateObject и передаётся через environmentObject.
- Xcode-проект хранится в репозитории архивом `FyneTrack.xcodeproj.zip`. Сначала распаковать архив, затем открыть `FyneTrack.xcodeproj`.
- Текущие MARKETING_VERSION, CURRENT_PROJECT_VERSION, bundle identifier, deployment target и точные версии пакетов не были независимо подтверждены из архива. Историческая запись 2.0.7 в README не доказывает актуальную версию. Не придумывать версию.
- Локальная сборка требует Xcode, разрешения Swift Package Manager и корректной Signing & Capabilities. Для тестовой установки на своё устройство может использоваться Personal Team; распространение требует соответствующей подписи/аккаунта.

## 2. Продуктовая логика

- Есть два раздельных массива: ожидаемые расходы и фактические расходы.
- Суммы хранятся как `Int64 amountCents` — целые сотые доли выбранной валюты. Для ввода используется Decimal-based MoneyFormatter; не заменять денежную математику на Double.
- Уровни важности: 1 — необязательный, 2 — желательный, 3 — обязательный. Числа 1–3 используются в фильтрах, уведомлениях, аналитике и сериализации; менять их можно только с миграцией.
- Expense содержит UUID id, title, amountCents, optional nextPaymentDate, importance, category, createdAt, source и optional bankTransactionID.
- Категории имеют устойчивый String id, title и SF Symbol name. Есть стандартные «Подписки» и «Прочее», пользовательские категории. Удаление категории не должно удалять расходы, уже ссылающиеся на неё; фильтр по удалённой категории очищается.
- Валюты: RUB, USD, EUR, GBP, KZT, BYN, TRY, CNY, AED, CHF, CAD, AUD, PLN, UAH.
- Смена валюты меняет символ/формат отображения, **не конвертирует сохранённые значения**. Это намеренно и должно оставаться ясно обозначенным в UI.
- Темы automatic/light/dark; палитры orange/blue/purple/green/pink/cyan/solid; альтернативные иконки Light/Dark и варианты по палитре.
- Локальные уведомления можно включить, задать lead time 1–21 день и выбрать важность.
- Кнопка `i` на главном экране открывает единый экран отчёта напрямую. Вкладка «Статистика» показывает основную статистику, а ниже — подробную аналитику (важность, потенциальная экономия, сравнение ожидаемых/фактических расходов). Вкладка нейроотчёта использует локальную Qwen-модель.
- UI использует системные iOS grouped backgrounds и secondary grouped surfaces, системные разделители, сдержанный акцентный цвет и динамическую светлую/тёмную тему. Карточки не должны выглядеть как тяжёлые стеклянные панели; сохранять нативные контрасты, отступы и типографику.
- Переключение «Статистика / Нейроотчёт» выполняется внутри одного экрана через нативный SwiftUI crossfade. DistortionWave используется только для отдельного перехода от кнопки формирования нейроотчёта к готовому полноэкранному отчёту; обе стороны перехода имеют непрозрачный фон и не используют SwiftUI Material.
- Анимации управляются сохранённой настройкой AppSettings.animationsEnabled (по умолчанию true, обратная совместимость старых настроек сохранена). Настройка отключает градиентную анимацию селектора, полноэкранный переход нейроотчёта и локальный эффект кнопки добавления расхода.
- При входе в экран отчётов после проверки локальной модели Qwen запускается фоновая генерация для выбранного месяца. Кнопка показывает ProgressView во время генерации; нажатие во время ожидания ставит раскрытие в очередь. После готовности DistortionWavesKit DistortionWave выполняет полноэкранный вертикальный переход от геометрии кнопки формирования отчёта к готовому отчёту. Если отчёт уже готов, волна запускается сразу. Повторная генерация сворачивает волну обратно, запускает генерацию и повторно раскрывает отчёт по готовности.
- WaveActionButton используется только для кнопки «Добавить расход» в редакторе и использует DistortionWavesKit DistortionWave с .center style, ограниченный геометрией самой Capsule-кнопки. Нажатие сохраняет расход после завершения локальной волны. Кнопка на главном экране (плюс) не анимируется. При отключённых анимациях или системном Reduce Motion действия выполняются сразу без волны.
- DistortionWavesKit закреплён на upstream commit `a1b5bde2fb00fcecc4143f0f1d516f3bb5e5759a` из `https://github.com/Jakubantalik/Libraries.dev`; product `DistortionWavesKit`, MIT, iOS 17+.
- Xcode project остаётся архивом `FyneTrack.xcodeproj.zip`. Перед открытием запускай `bash scripts/prepare-xcode-project.sh`: он извлекает `FyneTrack.xcodeproj`, идемпотентно добавляет remote Swift package/product через Ruby gem `xcodeproj` и открывает проект. Извлечённый bundle исключён через `.gitignore`.
- `FyneTrack/WaveModeSelector.swift` — selector режимов отчёта и общий WaveActionButton с DistortionWavesKit-анимацией кнопки добавления расхода.
- GitHub Actions workflow `.github/workflows/ios-xcode-build.yml` подготавливает проект, разрешает SPM, собирает generic iOS device target и загружает архив проекта, device .app и лог. Simulator-сборка текущего llama.swift XCFramework не поддерживает: в бинарнике отсутствует simulator slice.

## 3. Архитектура и файлы

- `FyneTrack/FyneTrackApp.swift` — SwiftUI entry point, создание AppStore и environment injection.
- `FyneTrack/AppStore.swift` — @MainActor ObservableObject, расходы, настройки, UserDefaults persistence, уведомления, Premium entitlement и `DeveloperDiagnostics` (локальная консоль/технический снимок).
- `FyneTrack/ContentView.swift` — основной экран, режим expected/actual, суммы, список, фильтры, сортировки, sheets, edge panels, свайпы, title-tap Easter egg. Файл большой (~1000 строк); осторожно разделять состояние и gesture ownership.
- `FyneTrack/ExpenseEditorView.swift` — создание/редактирование расходов, Decimal amount input, дата, важность, категория, удаление.
- `FyneTrack/FiltersView.swift` — расширенные фильтры, категории, важность, сортировка, сброс.
- `FyneTrack/SettingsView.swift` — палитра, иконка, тема, категории, bank placeholder, валюта, уведомления, Premium debug, отдельный раздел режима разработчика и экран консоли.
- `FyneTrack/Models.swift` — Expense, ExpenseCategory, AppSettings, AppCurrency, enums, MoneyFormatter-related models, PremiumAccessPolicy.
- `FyneTrack/Theme.swift` — градиенты, glass UI modifiers, money formatting и date helpers.
- `FyneTrack/NotificationManager.swift` — UserNotifications scheduling/cancellation.
- `FyneTrack/IconManager.swift` — UIApplication alternate app icons.
- `FyneTrack/ReportView.swift` — статистика месяца, category breakdown, partial-month logic, Qwen report UI and report validation; переключение режимов через SwiftUI crossfade.
- `FyneTrack/WaveModeSelector.swift` — DistortionWavesKit-backed circular transition selector for statistics/neuro report modes.
- `FyneTrack/QwenAIService.swift` — QwenModelManager download/verify/delete and llama inference engine.
- `FyneTrack/SyncArchitecture.swift` — типы и протоколы будущего provider-neutral sync; это не реализация CloudKit.
- `FyneTrack/Info.plist` — app metadata/platform settings.
- `FyneTrack/Assets.xcassets` — app icon catalog.
- `FyneTrack/Resources/FinancialAnalystPrompt.txt` — prompt для локальной модели.
- `FyneTrack/Scripts/embed-llama-framework.sh` — embedding helper для llama framework; проверять его соответствие текущему Xcode build phases.
- `FyneTrack.xcodeproj.zip` — проект Xcode.
- `SYNC_ARCHITECTURE.md` — описание будущей синхронизации.
- `TECHNICAL_DOCUMENTATION_RU_EN.md` — расширенная двуязычная техническая документация; сверять с кодом, поскольку в ней могут оставаться старые названия типов/описания.

## 4. Навигация и жесты — не ломать без проверки

- На главном экране есть верхняя панель: шестерёнка слева, бренд-заголовок по центру, плюс справа.
- Переключение ожидаемых/фактических расходов выполняется горизонтальным свайпом по основной области; жест имеет порог по горизонтальному смещению и не должен срабатывать при вертикальном скролле.
- Краевой свайп слева открывает боковую панель отчёта; отдельный промежуточный экран аналитики удалён.
- Краевой свайп справа открывает быстрый экран создания нового расхода.
- Открытая edge panel закрывается обратным свайпом/тапом; при открытом sheet или edge panel конкурирующие жесты блокируются.
- Настройки и редактор также открываются модальными sheet flows.
- Пользовательский переключатель полного отключения свайпов был удалён по решению пользователя. **Не возвращать настройку swipesEnabled и не добавлять глобальный gesture toggle.** Само жестовое управление остаётся важной частью UX.
- Исторически были боковые жесты и переключение режимов; при изменении layout проверять зоны краёв, ScrollView и конкуренцию с системными navigation gestures.
- Категорийный фильтр автоматически очищается, если выбранная категория удалена.

## 5. Намеренная Easter egg

- В `ContentView.swift` на заголовке `ƒyneTrack` ведётся счётчик нажатий.
- Каждые семь нажатий запускают короткую анимацию SmileRainOverlay примерно на 2.35 секунды.
- Пользователь явно подтвердил, что пасхалка ему нравится и её нужно оставить.
- Не удалять, не отключать и не переписывать поведение пасхалки при «чистке», рефакторинге или упрощении заголовка без прямой просьбы.
- Android-порт также содержит семитаповую smile/rain Easter egg; сохранять согласованность.

## 6. Локальное хранение и обратная совместимость

- AppStore хранит данные в UserDefaults JSON:
  - `FyneTrack.expenses.v1`
  - `FyneTrack.actualExpenses.v1`
  - `FyneTrack.settings.v1`
- Валюта дополнительно записывается под `FyneTrack.currencyCode`, потому что отчётный код читает этот ключ напрямую. При изменении схемы не допускать рассинхронизации этого ключа с `settings.currency`.
- AppStore загружает expected и actual независимо через JSONDecoder.
- **Существенный риск текущего persistence:** если JSON-массив расхода повреждён и decode не проходит, текущий `load()` просто не присваивает декодированное значение (остаётся пустой массив). В отличие от Android FyneStore, явной recovery-копии и диагностического сообщения для raw JSON здесь нет. Не вызывать автоматическую перезапись/сохранение пустого массива до того, как пользовательские данные можно восстановить. Следующая задача для надёжности — backup raw UserDefaults payload и логирование decode failure.
- AppSettings использует decodeIfPresent/defaults для новых полей; при пустом списке категорий назначаются defaults. Сохранять backward compatibility при добавлении новых полей.
- AppStore после изменений ожидаемых расходов обновляет уведомления; изменения фактических расходов не должны влиять на reminder schedule.
- При изменении настроек notificationDays clamp 1...21.
- Не удалять ключи `.v1` и не менять Codable schema без явной миграции/обратной совместимости. Не переносить данные на iCloud самовольно.

## 7. Отчёты и денежная логика

- `ReportView.swift` содержит `ExpenseReportStatistics` с schemaVersion 2, периодом, валютой, expected/actual totals, разницей, counts, partial-month flags и breakdown по категориям.
- Разница определяется как фактические расходы минус ожидаемые:
  - отрицательная — экономия;
  - положительная — перерасход;
  - ноль — соответствие плану.
- Для текущего месяца сравнивается только уже прошедшая часть месяца: expected expenses с датой в пределах comparison period сопоставляются с actual за тот же период. Полный месячный expected total хранится отдельно для контекста.
- Для записи без nextPaymentDate используется createdAt как дата попадания в отчёт.
- Суммы суммируются с saturating arithmetic, чтобы не допускать Int64 overflow.
- Отчёт группирует expected/actual по category id, рассчитывает экономию и превышение лимита.
- Не менять правила partial month без тестов на текущий месяц, завершённый месяц, пустые данные и незапланированные расходы.
- Текстовые финансовые выводы сначала рассчитываются детерминированно Swift-кодом. Qwen не должна самостоятельно вычислять суммы, разницы, валютные курсы или классифицировать категории. Она получает подготовленные факты и помогает с формулировками.
- При формировании отчёта запрещено превращать смену валюты отображения в конвертацию. Суммы в базе — это просто сотые доли выбранной валюты на момент ввода; историческая валюта каждой записи отдельно не сохраняется.

## 8. Qwen / llama.cpp

- В коде используется `LlamaSwift` и локальная Qwen3-0.6B Q8_0 GGUF.
- URL модели: Hugging Face Qwen/Qwen3-0.6B-GGUF, файл `Qwen3-0.6B-Q8_0.gguf`.
- Ожидаемый размер файла: 639,446,688 bytes (примерно 639 MB).
- В коде закреплены SHA-256 и проверка целостности; не менять expected size/hash без проверки нового артефакта.
- Модель загружается по запросу, отдельно от приложения, не хранится в Git и не должна включаться в обычный исходный архив.
- Менеджер модели имеет состояния checking/notDownloaded/downloading/cancelling/verifying/ready/failed, умеет отменять загрузку, проверять существующий файл и удалять модель.
- Перед удалением выгружается модель из inference engine. После загрузки/перемещения файла нужно проверять размер и SHA-256.
- Модель хранится в Application Support; не путать с UserDefaults и не синхронизировать GGUF через iCloud.
- Интернет нужен для загрузки GGUF и разрешения Swift Package dependencies, но обычное ведение расходов и статистический отчёт работают локально.
- В случае PhaseScriptExecution failed проверять полный build log, Xcode Build Phases, пути к llama framework, архитектуры, права выполнения shell scripts и состояние SwiftPM; не лечить ошибку удалением скрипта вслепую.
- Не утверждать, что нейроотчёт работает на конкретном устройстве, пока не проверены загрузка модели, inference и память на физическом устройстве.

## 9. Уведомления и alternate icons

### Notifications
- Используется UserNotifications.
- Запрашиваются alert/sound/badge permissions при включении.
- Перед перепланированием удаляются ожидающие requests с префиксом `fynetrack.expense.`.
- Уведомления создаются для ожидаемых расходов с nextPaymentDate и выбранной важностью; в коде берутся до 60 ближайших eligible расходов.
- Напоминание ставится на календарную дату paymentDate минус notificationDays, с проверкой, что reminderDate ещё в будущем.
- Текст: «Скоро списание», название расхода и сумма. Проверять часовой пояс, переходы DST, разрешение, отзыв разрешения, повторное планирование и лимиты pending notifications.

### Alternate app icons
- IconManager использует `UIApplication.shared.supportsAlternateIcons` и `setAlternateIconName`.
- automatic выбирает Light/Dark по colorScheme; light/dark — фиксированные варианты; gradient — подготовленный вариант под выбранную палитру.
- Ассеты должны совпадать с именами alternate icons, зарегистрированными в Xcode project. Одних PNG в Assets.xcassets недостаточно — сверять проектные настройки.
- Ошибка установки иконки сейчас логируется через print; на физическом устройстве проверять все варианты и смену системной темы.

## 10. Premium и банковский placeholder

- AppStore вычисляет hasPremiumAccess через PremiumAccessPolicy: подтверждённый entitlement даёт доступ; debug override работает только в DEBUG; Release без подтверждённой покупки не должен выдавать Premium.
- В SettingsView Premium debug toggle доступен только в DEBUG; в Release показан disabled placeholder.
- Полноценная StoreKit purchase/transaction verification/restore flow в текущем репозитории не подтверждена и не должна описываться как реализованная.
- В SettingsView есть «Банковские счета» / «Подключение к банку»; текст прямо сообщает, что подключение банков и импорт операций находятся в разработке. Это placeholder, не реальная интеграция.
- `Expense.source` и `bankTransactionID` — поля модели для будущего источника/дедупликации, не доказательство импорта.
- Не делать банковский переключатель рабочим без согласованного API, auth, privacy/security design и UX.

## 11. Синхронизация

- `SyncArchitecture.swift` определяет provider-neutral модели: SyncChange, SyncCursor, SyncBatch, SyncAvailability, ExpenseSyncProvider, SyncConflictPolicy, SyncPayloadCodec.
- Есть концепция tombstone для удаления, cursor и deterministic conflict ordering по revision/modifiedAt.
- **Реальной синхронизации нет:** нет CloudKit provider, network transport, subscriptions, upload queue, pull loop, retry policy, schema migration или интеграции с AppStore.
- Наличие файла — архитектурная заготовка/контракт, не feature.
- В будущем синхронизация должна учитывать удаления, конфликты, повторную доставку, устойчивые UUID, offline changes, миграцию и приватность. Не начинать реализацию без отдельного плана и проверки iCloud capabilities/entitlements.

## 12. История известных проблем и исправлений

### iOS — ошибки сборки/компиляции, встречавшиеся в работе
- В одной из предыдущих итераций Xcode выдавал `Cannot find 'gesturesSection' in SettingsView` (строка 31). Это была ошибка согласования структуры SettingsView/ссылки на отсутствующий section; в текущем дереве SettingsView использует gradientSection, iconSection, themeSection, categoriesSection, bankConnectionSection, currencySection, notificationSection, premiumDebugSection, signature. Не считать старую ошибку активной, но при рефакторинге сверять все section references.
- Также встречалась общая ошибка `Command PhaseScriptExecution failed`. Она не указывает на единственную причину. Проверять полный Xcode build log, конкретный Run Script Phase, путь к скрипту, executable bit, shebang, env vars, llama framework embedding и доступность исходного framework.
- В прошлом проект собирался/устанавливался без платной Apple Developer Program через Personal Team; подпись может истекать и требует повторной установки/подписания. Не обещать бессрочную установку.
- После изменений проекта/пакетов обязательно делать clean build, а не только проверять синтаксис отдельных Swift-файлов.

### iOS — устойчивые тонкие места
- UserDefaults JSON decode errors сейчас не имеют Android-подобного recovery backup; риск потери доступа к данным при повреждении payload описан выше.
- Валюта хранится в AppSettings и зеркальном ключе UserDefaults; не рассинхронизировать.
- Жесты edge panels, mode switch и вертикальный scroll могут конфликтовать. При UI changes тестировать на реальном iPhone и симуляторе.
- Семитаповая smile-rain Easter egg — intentional; сохранить.
- Qwen загрузка/inference зависит от SwiftPM и нативной llama integration; build phase script errors нельзя лечить удалением embed script без понимания его назначения.
- Версии Xcode project archive и реальные build settings пока не сверены с контекстом; любые claims о bundle id/build version требуют проверки архива.

## 13. Проверки перед релизом

1. Распаковать `FyneTrack.xcodeproj.zip`; проверить MARKETING_VERSION, CURRENT_PROJECT_VERSION, PRODUCT_BUNDLE_IDENTIFIER, IPHONEOS_DEPLOYMENT_TARGET, signing settings, build configurations и package references.
2. Выполнить чистую сборку для iOS simulator и физического устройства на поддерживаемой версии Xcode.
3. Проверить CRUD expected/actual, суммы на больших значениях, ввод запятой/точки, смену валюты, пользовательские категории, удаление категории, фильтры, сортировки и сохранность данных после перезапуска.
4. Проверить навигацию: left-edge report, right-edge new expense, mode-switch swipe, sheet presentation/dismissal, вертикальный scroll и системные edge gestures.
5. Проверить 7-tap Easter egg; она должна сохраниться.
6. Проверить уведомления: permission grant/deny/revoke, lead time, priority, редактирование/удаление расхода, перезапуск приложения.
7. Проверить alternate icons в реальном приложении, включая automatic theme changes.
8. Проверить Qwen: загрузка, отмена, SHA mismatch, недостаток места, удаление, повторная загрузка, inference и поведение при сворачивании приложения.
9. Проверить Premium Release gating; debug override не должен работать в Release.
10. Проверить повреждённый UserDefaults payload на копии данных и добавить recovery path до широкого релиза.
11. Проверить privacy disclosures: финансовые записи локальны; модель скачивается отдельно; не заявлять cloud sync или bank import.

## 14. Рабочее соглашение

- Перед задачей читать этот файл, README и CHANGELOG, затем связанные исходники.
- Не коммитить прямо в main: отдельная ветка → изменения → diff → доступные проверки → PR. Не сливать PR без явного согласия пользователя.
- После задачи обновлять CHANGELOG и PROJECT_CONTEXT при изменении архитектуры, поведения, ограничений или списка известных проблем.
- Версионирование: обычное изменение — patch +1; существенный фикс/изменение — minor +1 с обнулением patch; глобальное изменение — major +1 с обнулением остальных частей.
- Архив: `FyneTrack-iOS-[версия].zip`.
- Не добавлять комментарии в исходники, если пользователь явно не просил; пояснения хранить в документации.
- Не удалять функции/пасхалки и не менять UX «заодно» при рефакторинге.
- Не добавлять в Git GGUF, signing certificates, private keys, provisioning profiles, DerivedData, локальные настройки Xcode и secrets.

## 15. Source refresh script

- `update_fynetrack_ios.sh` находится в корне и предназначен для macOS.
- Проверяет SHA удалённой ветки `main`; если локальная Git-копия чистая и совпадает с origin/main, скачивание пропускается.
- Иначе клонирует main во временную папку и заменяет локальный каталог проекта. Обновляет именно main, не открытые PR и не feature branches.
- Запускается по абсолютному пути из любого рабочего каталога.
- Важно: обновление заменяет каталог целиком и удаляет незакоммиченные изменения, untracked файлы, локальные настройки и результаты сборки. Сохранить нужное в Git или отдельно до запуска.


## 13. Режим разработчика и диагностическая консоль

- Активация доступна только при создании нового расхода: введи сумму `5534078` (MoneyFormatter преобразует её в `553407800` cents), выбери важность `3` и нажми кнопку действия. В этот момент `ExpenseEditorView.save()` включает `AppSettings.developerModeEnabled`, пишет диагностическое событие и закрывает редактор. `onSave` не вызывается, поэтому расход не создаётся.
- Редактирование существующей записи не активирует режим. Название, категория и дата для активации не требуются.
- Флаг `developerModeEnabled` добавлен в Codable `AppSettings` и CodingKeys с `decodeIfPresent(... ) ?? false`, поэтому существующие `FyneTrack.settings.v1` продолжают декодироваться.
- В `SettingsView.swift` добавлен отдельный блок «Режим разработчика» и отдельный экран `DeveloperModeView`; существующий Premium debug section остаётся отдельной функцией. В активном режиме его можно выключить отдельной кнопкой в этом же разделе настроек. В активном режиме его можно выключить отдельной кнопкой в этом же разделе настроек.
- `DeveloperDiagnostics` в `AppStore.swift` хранит не более 500 строк в UserDefaults `FyneTrack.developerConsole.v1`. Строки имеют ISO-8601 timestamp и категорию события. Источники: AppStore lifecycle/CRUD/settings, ошибки декодирования UserDefaults, notifications и Qwen model state transitions.
- Технический снимок включает bundle/version/build, модель устройства и hardware identifier, iOS version, locale/timezone, физическую память, свободное/общее хранилище, количество expected/actual расходов и категорий, currency/theme/palette, notification setting, developer/Premium flags, placeholder bank toggle, Qwen state и наличие/размер GGUF.
- Кнопка «Скопировать консоль» помещает снимок и журнал в системный clipboard; «Очистить» удаляет журнал. Снимок обновляется при открытии экрана.
- Диагностика не должна записывать expense title, amount, dates, bankTransactionID, сырые UserDefaults JSON, prompt или сгенерированный финансовый отчёт. Для CRUD записывается только действие и тип списка; для ошибок хранения — контекст ключа и факт ошибки.
- Лог хранится локально, не отправляется автоматически. Пользователь сам решает, копировать и передавать его.
- Версия Xcode target не повышена: текущие MARKETING_VERSION/CURRENT_PROJECT_VERSION по-прежнему нужно проверить в распакованном `FyneTrack.xcodeproj.zip`, прежде чем менять номер сборки.

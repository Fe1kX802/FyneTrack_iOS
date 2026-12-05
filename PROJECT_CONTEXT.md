# FyneTrack iOS — Project Context

## Project identity

- Repository: `Fe1kX802/FyneTrack_iOS`
- Default branch: `main`
- Platform: iOS 17.0 or newer (as documented in the project README)
- UI/framework: SwiftUI
- Language: Swift
- App entry point: `FyneTrack/FyneTrackApp.swift`
- Main state owner: `AppStore`, injected into the view hierarchy as an environment object
- Xcode project: supplied as `FyneTrack.xcodeproj.zip`; extract it before opening in Xcode
- Current marketing version/build number: not independently verified from the checked-in Xcode project archive. The README history records 2.0.7, but that is not proof of the current target build settings.

## Source layout

- `FyneTrack/FyneTrackApp.swift` — SwiftUI application entry point and shared store injection.
- `FyneTrack/ContentView.swift` — main screen, expected/actual expense mode, filters, sorting, totals, sheets and edge panels.
- `FyneTrack/ExpenseEditorView.swift` — expense editing UI.
- `FyneTrack/FiltersView.swift` — extended filters.
- `FyneTrack/SettingsView.swift` — appearance, icon, theme, categories, currency, notifications, bank-connection placeholder and Premium debug controls.
- `FyneTrack/Models.swift` — expense/category/settings/currency models and Premium access policy.
- `FyneTrack/NotificationManager.swift` — local notification handling.
- `FyneTrack/IconManager.swift` — alternate app icon selection.
- `FyneTrack/ReportView.swift` — expense analytics and report UI.
- `FyneTrack/QwenAIService.swift` — local Qwen model download, integrity verification and inference integration.
- `FyneTrack/SyncArchitecture.swift` — provider-neutral sync contracts, change/cursor models, payload codec and conflict ordering. This is not a CloudKit implementation.
- `FyneTrack/Theme.swift` — app appearance and gradient styling.
- `FyneTrack/Info.plist` — app metadata and platform configuration.
- `FyneTrack/Assets.xcassets/` — app icon asset catalog.
- `FyneTrack/Resources/FinancialAnalystPrompt.txt` — prompt bundled with the app.
- `FyneTrack/Scripts/embed-llama-framework.sh` — helper script related to llama framework embedding.
- `SYNC_ARCHITECTURE.md` — sync design notes.
- `TECHNICAL_DOCUMENTATION_RU_EN.md` — bilingual technical documentation.

## Product behavior recorded in source/docs

- Expected and actual expenses are represented separately.
- Amounts are stored as integer minor units (`Int64` cents/kopecks); display formatting depends on the selected currency.
- Expense records include title, amount, optional next-payment date, importance (1–3), category, creation date and source metadata.
- Categories can be added and removed; deleting a category does not delete already stored expense records.
- Currency choices include RUB, USD, EUR, GBP, KZT, BYN, TRY, CNY, AED, CHF, CAD, AUD, PLN and UAH. Changing the display currency does not perform exchange conversion.
- Appearance settings include automatic/light/dark theme, gradient presets and alternate app icon modes.
- Local notifications can be configured by lead time and importance.
- The report flow includes a statistical report and an optional local Qwen3-0.6B worded report. The GGUF model is downloaded separately and is not intended to be committed.
- The Premium debug override is intended for Debug builds; Release access must rely on verified entitlement.
- The settings UI contains a bank-connection switch, but this alone is not a bank integration.
- Data persistence is described in README as local on-device storage. Do not claim cross-device sync is implemented.

## Dependencies and external resources

- The AI implementation imports `LlamaSwift` and downloads `Qwen3-0.6B-Q8_0.gguf` from Hugging Face when requested.
- The model is stored under the app's Application Support directory and excluded from iCloud backup by the model manager.
- The model file is large and must not be added to Git.
- Xcode must resolve the Swift Package dependency before building the AI-enabled target.

## Build and verification

1. Extract `FyneTrack.xcodeproj.zip`.
2. Open the extracted `FyneTrack.xcodeproj` in Xcode.
3. Select the `FyneTrack` target and configure Signing & Capabilities with a development team.
4. Allow Xcode/Swift Package Manager to resolve dependencies.
5. Build for an iOS 17+ simulator.
6. Run on a physical device to validate notifications, alternate icons, storage and local model behavior.

No successful build or device test is asserted by this repository documentation. Record actual Xcode version, target version/build and test results after they are run.

## Repository hygiene

- Keep Xcode user data, DerivedData, local signing material, provisioning profiles, build products and downloaded GGUF model files out of Git.
- Keep source assets, project configuration, scripts and documentation in Git.
- The checked-in Xcode project is currently packaged as `FyneTrack.xcodeproj.zip`. Do not remove it or replace it without verifying a usable project file is committed.
- Never commit signing certificates, private keys, provisioning profiles, API tokens or personal machine configuration.

## Known gaps / verification items

- Verify the Xcode project archive contents and the target's actual `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`, bundle identifier and deployment target.
- The seven-tap smile-rain easter egg in `ContentView.swift` is intentional and should be retained. Do not remove it during cleanup or refactoring without an explicit request.
- Verify that all README feature descriptions match current source and the actual project archive.
- CloudKit sync is not implemented; `SyncArchitecture.swift` is an abstraction/contract only.
- Bank import is not implemented merely because a setting toggle exists.
- StoreKit purchase/entitlement integration must be verified before describing Premium as commercially active.
- Run a clean Xcode build and physical-device smoke test before release.

## Working agreement

- Do not commit directly to `main`; create a task branch and open a pull request.
- Before every task, read this file, `CHANGELOG.md` and `README.md`.
- After each task, update the changelog and context when relevant.
- Versioning policy: ordinary fix increments the last number; substantial change increments the middle number; global rewrite increments the first number.
- Archive naming: `FyneTrack-iOS-[version].zip`.

## Source refresh scripts

- `update_fynetrack_ios.sh` — Bash-скрипт для macOS, который можно запускать по абсолютному пути из любого рабочего каталога.
- Скрипт проверяет удалённый SHA ветки `main`. Если локальная Git-копия чистая и уже на этом SHA, обновление пропускается.
- Иначе он клонирует актуальный `main` во временный каталог, затем заменяет текущую папку проекта. При ошибке замены trap пытается восстановить прежнюю папку.
- Нужны Git, интернет и настроенная Git-аутентификация для приватного репозитория.
- Обновление намеренно удаляет локальные незакоммиченные изменения, неотслеживаемые файлы, локальные настройки и результаты сборки внутри папки проекта. Перед запуском сохранить всё нужное в Git или отдельно.
- Скрипт обновляет именно `main`, а не открытые PR и не локальные feature-ветки.

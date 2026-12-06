import Foundation
import Combine
import CryptoKit
import LlamaSwift



@MainActor
final class QwenModelManager: NSObject, ObservableObject, @preconcurrency URLSessionDownloadDelegate {
    static let shared = QwenModelManager()

    enum State: Equatable {
        case checking
        case notDownloaded
        case downloading(Double)
        case cancelling
        case verifying
        case ready
        case failed(String)

        var diagnosticLabel: String {
            switch self {
            case .checking: return "checking"
            case .notDownloaded: return "notDownloaded"
            case .downloading(_): return "downloading"
            case .cancelling: return "cancelling"
            case .verifying: return "verifying"
            case .ready: return "ready"
            case .failed(_): return "failed"
            }
        }
    }

    @Published private(set) var state: State = .checking {
        didSet {
            guard oldValue.diagnosticLabel != state.diagnosticLabel else { return }
            DeveloperDiagnostics.shared.record("Qwen", "Model state: \(state.diagnosticLabel)")
        }
    }

    static let modelFileName = "Qwen3-0.6B-Q8_0.gguf"
    static let approximateSize = "639 МБ"

    
    private static let modelURL = URL(string: "https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/resolve/main/Qwen3-0.6B-Q8_0.gguf")!
    private static let expectedFileSize: UInt64 = 639_446_688
    private static let expectedSHA256 = "9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031"
    private static let verifiedSignatureKey = "FyneTrack.Qwen.Q8_0.verifiedSignature.v1"

    private var session: URLSession?
    private var downloadTask: URLSessionDownloadTask?
    private var userCancelledDownload = false

    var localModelURL: URL {
        Self.modelDirectory.appendingPathComponent(Self.modelFileName)
    }

    private static var modelDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FyneTrack/Models", isDirectory: true)
    }

    func refreshAvailability() async {
        guard downloadTask == nil else { return }
        if case .verifying = state { return }

        state = .checking
        let url = localModelURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            state = .notDownloaded
            return
        }

        do {
            let signature = try Self.fileSignature(for: url)
            guard signature.size == Self.expectedFileSize else {
                try? FileManager.default.removeItem(at: url)
                UserDefaults.standard.removeObject(forKey: Self.verifiedSignatureKey)
                state = .failed("Размер файла модели не совпадает с ожидаемым. Скачай модель заново.")
                return
            }

            
            
            if UserDefaults.standard.string(forKey: Self.verifiedSignatureKey) == signature.cacheValue {
                state = .ready
                return
            }

            state = .verifying
            let digest = try await Self.sha256(of: url)
            guard digest == Self.expectedSHA256 else {
                try? FileManager.default.removeItem(at: url)
                UserDefaults.standard.removeObject(forKey: Self.verifiedSignatureKey)
                state = .failed("Файл модели повреждён или не соответствует ожидаемой версии. Скачай его заново.")
                return
            }
            UserDefaults.standard.set(signature.cacheValue, forKey: Self.verifiedSignatureKey)
            state = .ready
        } catch {
            state = .failed("Не удалось проверить модель: \(error.localizedDescription)")
        }
    }

    func startDownload() {
        guard downloadTask == nil, session == nil else { return }

        do {
            try FileManager.default.createDirectory(
                at: Self.modelDirectory,
                withIntermediateDirectories: true,
                attributes: nil
            )

            var directoryURL = Self.modelDirectory
            var directoryValues = URLResourceValues()
            directoryValues.isExcludedFromBackup = true
            try directoryURL.setResourceValues(directoryValues)

            let resourceValues = try directoryURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            let requiredSpace = Int64(Self.expectedFileSize) + 128 * 1024 * 1024
            if let availableSpace = resourceValues.volumeAvailableCapacityForImportantUsage,
               availableSpace < requiredSpace {
                let availableMB = max(0, availableSpace / 1_048_576)
                state = .failed("Недостаточно свободного места. Доступно примерно \(availableMB) МБ, для загрузки нужно около 774 МБ.")
                return
            }
        } catch {
            state = .failed("Не удалось подготовить место для модели: \(error.localizedDescription)")
            return
        }

        userCancelledDownload = false
        state = .downloading(0)

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 60 * 60
        let newSession = URLSession(configuration: configuration, delegate: self, delegateQueue: .main)
        session = newSession
        let task = newSession.downloadTask(with: Self.modelURL)
        downloadTask = task
        task.resume()
    }

    func cancelDownload() {
        guard downloadTask != nil else { return }
        userCancelledDownload = true
        state = .cancelling
        downloadTask?.cancel()
    }

    func deleteModel() async {
        guard downloadTask == nil else { return }
        await LlamaInferenceEngine.shared.unloadModel()
        try? FileManager.default.removeItem(at: localModelURL)
        UserDefaults.standard.removeObject(forKey: Self.verifiedSignatureKey)
        state = .notDownloaded
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0), 1)
        state = .downloading(fraction)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard let response = downloadTask.response as? HTTPURLResponse,
              (200..<300).contains(response.statusCode) else {
            state = .failed("Сервер модели вернул некорректный ответ. Попробуй позже.")
            return
        }

        do {
            let temporaryAttributes = try FileManager.default.attributesOfItem(atPath: location.path)
            let downloadedSize = (temporaryAttributes[.size] as? NSNumber)?.uint64Value ?? 0
            guard downloadedSize == Self.expectedFileSize else {
                state = .failed("Скачан файл неожиданного размера. Проверь подключение и повтори загрузку.")
                return
            }

            let destination = localModelURL
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: location, to: destination)
            state = .verifying

            Task { [weak self] in
                guard let self else { return }
                do {
                    let digest = try await Self.sha256(of: destination)
                    guard digest == Self.expectedSHA256 else {
                        try? FileManager.default.removeItem(at: destination)
                        UserDefaults.standard.removeObject(forKey: Self.verifiedSignatureKey)
                        state = .failed("Контрольная сумма модели не совпала. Файл удалён; попробуй скачать ещё раз.")
                        return
                    }

                    var fileURL = destination
                    var fileValues = URLResourceValues()
                    fileValues.isExcludedFromBackup = true
                    try fileURL.setResourceValues(fileValues)
                    let signature = try Self.fileSignature(for: destination)
                    UserDefaults.standard.set(signature.cacheValue, forKey: Self.verifiedSignatureKey)
                    state = .ready
                } catch {
                    try? FileManager.default.removeItem(at: destination)
                    UserDefaults.standard.removeObject(forKey: Self.verifiedSignatureKey)
                    state = .failed("Не удалось проверить скачанную модель: \(error.localizedDescription)")
                }
            }
        } catch {
            state = .failed("Не удалось сохранить модель: \(error.localizedDescription)")
        }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        downloadTask = nil
        self.session?.finishTasksAndInvalidate()
        self.session = nil

        guard let error else { return }
        if userCancelledDownload || (error as NSError).code == NSURLErrorCancelled {
            state = .notDownloaded
        } else {
            state = .failed("Ошибка загрузки: \(error.localizedDescription)")
        }
    }

    private struct FileSignature {
        let size: UInt64
        let modifiedAt: TimeInterval

        var cacheValue: String { "\(size):\(modifiedAt)" }
    }

    private static func fileSignature(for url: URL) throws -> FileSignature {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
        let modifiedAt = (attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return FileSignature(size: size, modifiedAt: modifiedAt)
    }

    private static func sha256(of url: URL) async throws -> String {
        try await Task.detached(priority: .utility) {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }

            var hasher = SHA256()
            while true {
                let chunk = try handle.read(upToCount: 8 * 1024 * 1024) ?? Data()
                if chunk.isEmpty { break }
                hasher.update(data: chunk)
            }
            return hasher.finalize().map { String(format: "%02x", $0) }.joined()
        }.value
    }
}



struct FinancialReport: Decodable {
    let summary: String
    let positiveChanges: [String]
    let attentionPoints: [String]
    let trends: [String]
    let recommendations: [String]
    let conclusion: String

    enum CodingKeys: String, CodingKey {
        case summary
        case positiveChanges = "positive_changes"
        case attentionPoints = "attention_points"
        case trends
        case recommendations
        case conclusion
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        summary = (try? container.decode(String.self, forKey: .summary)) ?? "Qwen сформировала отчёт, но не смогла заполнить общую оценку."
        positiveChanges = (try? container.decode([String].self, forKey: .positiveChanges)) ?? []
        attentionPoints = (try? container.decode([String].self, forKey: .attentionPoints)) ?? []
        trends = (try? container.decode([String].self, forKey: .trends)) ?? []
        recommendations = (try? container.decode([String].self, forKey: .recommendations)) ?? []
        conclusion = (try? container.decode(String.self, forKey: .conclusion)) ?? ""
    }

    static func decodeOrUsePlainText(_ raw: String) -> FinancialReport {
        let cleaned = raw
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let firstBrace = cleaned.firstIndex(of: "{"),
           let lastBrace = cleaned.lastIndex(of: "}"),
           firstBrace <= lastBrace {
            let json = String(cleaned[firstBrace...lastBrace])
            if let data = json.data(using: .utf8),
               let report = try? JSONDecoder().decode(FinancialReport.self, from: data) {
                return report
            }
        }

        return FinancialReport(
            summary: cleaned.isEmpty ? "Модель не вернула текст отчёта." : cleaned,
            positiveChanges: [],
            attentionPoints: [],
            trends: [],
            recommendations: [],
            conclusion: ""
        )
    }

    private init(
        summary: String,
        positiveChanges: [String],
        attentionPoints: [String],
        trends: [String],
        recommendations: [String],
        conclusion: String
    ) {
        self.summary = summary
        self.positiveChanges = positiveChanges
        self.attentionPoints = attentionPoints
        self.trends = trends
        self.recommendations = recommendations
        self.conclusion = conclusion
    }

    
    
    func validated(using statistics: ExpenseReportStatistics) -> FinancialReport {
        let savings = statistics.savingsCategories.prefix(6).map { category in
            let amount = Self.absolute(category.differenceCents)
            return "В категории «\(category.title)» план составлял \(MoneyFormatter.string(fromCents: category.expectedCents)), фактические расходы — \(MoneyFormatter.string(fromCents: category.actualCents)). Экономия составила \(MoneyFormatter.string(fromCents: amount))."
        }

        let overLimit = statistics.overLimitCategories.prefix(6).map { category in
            if category.expectedCents == 0 {
                return "В категории «\(category.title)» расходы не были запланированы, однако фактически потрачено \(MoneyFormatter.string(fromCents: category.actualCents)). Это незапланированный расход."
            }
            return "В категории «\(category.title)» план составлял \(MoneyFormatter.string(fromCents: category.expectedCents)), фактические расходы — \(MoneyFormatter.string(fromCents: category.actualCents)). Лимит превышен на \(MoneyFormatter.string(fromCents: category.differenceCents))."
        }

        let periodTrends = statistics.partialPeriodStatusText.map { [$0] } ?? []
        return FinancialReport(
            summary: statistics.deterministicSummary,
            positiveChanges: savings,
            attentionPoints: overLimit,
            trends: periodTrends,
            recommendations: recommendations,
            conclusion: conclusion
        )
    }

    private static func absolute(_ value: Int64) -> Int64 {
        value == Int64.min ? Int64.max : abs(value)
    }
}



enum QwenFinancialReportGenerator {
    static func generate(
        statistics: ExpenseReportStatistics,
        modelURL: URL
    ) async throws -> FinancialReport {
        await MainActor.run { DeveloperDiagnostics.shared.record("Qwen", "Financial report inference started") }
        do {
            let prompt = try makePrompt(statistics: statistics)
            let raw = try await LlamaInferenceEngine.shared.generate(prompt: prompt, modelURL: modelURL)
            let decoded = FinancialReport.decodeOrUsePlainText(raw)
            let report = decoded.validated(using: statistics)
            await MainActor.run { DeveloperDiagnostics.shared.record("Qwen", "Financial report inference completed") }
            return report
        } catch {
            await MainActor.run { DeveloperDiagnostics.shared.record("Qwen", "Financial report inference failed (\(type(of: error)))") }
            throw error
        }
    }

    private static func makePrompt(statistics: ExpenseReportStatistics) throws -> String {
        func status(for difference: Int64) -> String {
            if difference < 0 { return "saving" }
            if difference > 0 { return "over_limit" }
            return "on_plan"
        }

        func categoryPayload(_ category: ExpenseReportCategory) -> [String: String] {
            [
                "name": category.title,
                "actual_amount": majorUnits(category.actualCents),
                "expected_amount": majorUnits(category.expectedCents),
                "difference_amount": majorUnits(category.differenceCents),
                "status": status(for: category.differenceCents),
                "actual_count": String(category.actualCount),
                "expected_count": String(category.expectedCount)
            ]
        }

        let categories = statistics.categories.prefix(30).map(categoryPayload)
        let largestSavings = statistics.savingsCategories.prefix(6).map(categoryPayload)
        let overLimitCategories = statistics.overLimitCategories.prefix(6).map(categoryPayload)

        let payload: [String: Any] = [
            "schema_version": statistics.schemaVersion,
            "period": statistics.periodLabel,
            "period_title": statistics.periodTitle,
            "currency": statistics.currencyCode,
            "money_unit": statistics.currencyCode,
            "difference_definition": "actual minus expected; negative means saving and under plan; positive means overspending and over the user limit; zero means on plan",
            "overall_status": statistics.overallStatus,
            "period_progress": [
                "is_partial_month": statistics.isPartialMonth,
                "days_elapsed": statistics.daysElapsed,
                "days_in_month": statistics.daysInMonth,
                "expected_to_date_amount": majorUnits(statistics.expectedTotalCents),
                "actual_to_date_amount": majorUnits(statistics.actualTotalCents),
                "expected_full_month_amount": majorUnits(statistics.expectedFullMonthTotalCents),
                "current_status_text": statistics.partialPeriodStatusText ?? ""
            ],
            "totals": [
                "actual_amount": majorUnits(statistics.actualTotalCents),
                "expected_amount": majorUnits(statistics.expectedTotalCents),
                "difference_amount": majorUnits(statistics.differenceCents),
                "status": statistics.overallStatus,
                "actual_count": statistics.actualCount,
                "expected_count": statistics.expectedCount
            ],
            "categories": categories,
            "largest_savings": largestSavings,
            "over_limit_categories": overLimitCategories,
            "category_note": "Category status values are authoritative and must never be reclassified. negative difference means saving; positive difference means overspending. Lists largest_savings and over_limit_categories are pre-sorted by deviation size. Totals cover the selected month comparison period only."
        ]

        let json = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        let jsonText = String(decoding: json, as: UTF8.self)
        let systemPrompt = loadMasterPrompt()

        
        return """
        <|im_start|>system
        \(systemPrompt)
        <|im_end|>
        <|im_start|>user
        Подготовь развёрнутый отчёт по следующим данным FyneTrack. Все числовые показатели и статусы категорий уже рассчитаны приложением. Никогда не меняй знак отклонения и статус. Отрицательная разница означает экономию, положительная — перерасход. Для текущего незавершённого месяца используй только сопоставимые данные по прошедшим дням и явно укажи, что итог предварительный:
        \(jsonText)
        <|im_end|>
        <|im_start|>assistant
        /no_think
        """
    }

    private static func loadMasterPrompt() -> String {
        if let url = Bundle.main.url(forResource: "FinancialAnalystPrompt", withExtension: "txt"),
           let prompt = try? String(contentsOf: url, encoding: .utf8),
           !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return prompt
        }

        
        return """
        Ты — финансовый аналитик FyneTrack. Помогай контролировать личные расходы и соблюдать установленные пользователем лимиты.
        Не предлагай новые покупки, услуги, ремонты, улучшения, дополнительные траты, увеличение бюджета или расходование экономии.
        Используй только переданный JSON. Не выдумывай суммы, причины, привычки и динамику. Все суммы и статусы уже рассчитаны приложением. Используй валюту из поля money_unit.
        КРИТИЧЕСКИ ВАЖНО: отклонение = факт минус план. Отрицательное значение — ЭКОНОМИЯ; положительное — ПЕРЕРАСХОД; ноль — план соблюдён. Никогда не называй отрицательную разницу перерасходом. Не переопределяй поле status.
        Используй массив largest_savings как источник категорий с максимальной экономией, а over_limit_categories — как источник превышенных лимитов. Не добавляй категорию в другой список.
        Названия категорий копируй точно. Не придумывай причины отклонений и не вычисляй новые проценты.
        Если is_partial_month=true, месяц ещё продолжается. Прямо скажи, что полной картины пока нет, назови число прошедших дней и оцени только текущую динамику на основе expected_to_date_rubles и actual_to_date_rubles. Если данных недостаточно, так и скажи. Не делай прогноз итоговых расходов.
        summary: 4–6 предложений с общими суммами и главным выводом. positive_changes: до 6 пунктов с категориями из largest_savings. attention_points: до 6 пунктов только из over_limit_categories; если список пуст, верни []. trends: для незавершённого месяца верни один пункт только с формулировкой текущего статуса из period_progress; для завершённого месяца верни []. recommendations: до 5 обоснованных советов только по сокращению/контролю расходов. conclusion: 2–3 предложения.
        Верни только валидный JSON с ключами summary, positive_changes, attention_points, trends, recommendations, conclusion. Без Markdown.
        """
    }

    private static func majorUnits(_ cents: Int64) -> String {
        let decimal = Decimal(cents) / Decimal(100)
        return NSDecimalNumber(decimal: decimal).stringValue
    }
}




final class LlamaInferenceEngine: @unchecked Sendable {
    static let shared = LlamaInferenceEngine()

    private let queue = DispatchQueue(label: "com.ife1kx.FyneTrack.qwen", qos: .userInitiated)
    private var cachedModel: OpaquePointer?
    private var cachedModelPath: String?
    private var backendInitialized = false

    private init() {}

    func unloadModel() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async {
                if let model = self.cachedModel {
                    llama_model_free(model)
                    self.cachedModel = nil
                    self.cachedModelPath = nil
                }
                continuation.resume()
            }
        }
    }

    func generate(prompt: String, modelURL: URL) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    let text = try self.run(prompt: prompt, modelURL: modelURL)
                    continuation.resume(returning: text)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func run(prompt: String, modelURL: URL) throws -> String {
        if !backendInitialized {
            llama_backend_init()
            backendInitialized = true
        }

        let modelPath = modelURL.path
        if cachedModel == nil || cachedModelPath != modelPath {
            if let cachedModel { llama_model_free(cachedModel) }
            var modelParams = llama_model_default_params()
            modelParams.n_gpu_layers = 99 
            guard let loaded = modelPath.withCString({ llama_model_load_from_file($0, modelParams) }) else {
                throw QwenGenerationError.modelLoadFailed
            }
            cachedModel = loaded
            cachedModelPath = modelPath
        }

        guard let model = cachedModel else { throw QwenGenerationError.modelLoadFailed }

        var contextParams = llama_context_default_params()
        contextParams.n_ctx = 4608
        contextParams.n_batch = 512
        contextParams.n_ubatch = 512
        guard let context = llama_init_from_model(model, contextParams) else {
            throw QwenGenerationError.contextCreationFailed
        }
        defer { llama_free(context) }

        let vocab = llama_model_get_vocab(model)
        let utf8Count = prompt.utf8.count
        var tokens = [llama_token](repeating: 0, count: utf8Count + 64)
        var tokenCount = prompt.withCString {
            llama_tokenize(vocab, $0, Int32(utf8Count), &tokens, Int32(tokens.count), true, true)
        }
        if tokenCount < 0 {
            tokens = [llama_token](repeating: 0, count: Int(-tokenCount) + 32)
            tokenCount = prompt.withCString {
                llama_tokenize(vocab, $0, Int32(utf8Count), &tokens, Int32(tokens.count), true, true)
            }
        }
        guard tokenCount > 0 else { throw QwenGenerationError.tokenizationFailed }
        let promptTokens = Array(tokens.prefix(Int(tokenCount)))
        guard promptTokens.count <= 3300 else { throw QwenGenerationError.promptTooLong }

        var batch = llama_batch_init(512, 0, 1)
        defer { llama_batch_free(batch) }

        
        let chunkSize = 512
        var chunkStart = 0
        while chunkStart < promptTokens.count {
            let chunkEnd = min(chunkStart + chunkSize, promptTokens.count)
            let chunkCount = chunkEnd - chunkStart
            batch.n_tokens = Int32(chunkCount)

            for offset in 0..<chunkCount {
                let absoluteIndex = chunkStart + offset
                batch.token[offset] = promptTokens[absoluteIndex]
                batch.pos[offset] = Int32(absoluteIndex)
                batch.n_seq_id[offset] = 1
                if let seqIDs = batch.seq_id, let seqID = seqIDs[offset] {
                    seqID[0] = 0
                }
                batch.logits[offset] = chunkEnd == promptTokens.count && offset == chunkCount - 1 ? 1 : 0
            }

            guard llama_decode(context, batch) == 0 else {
                throw QwenGenerationError.promptEvaluationFailed
            }
            chunkStart = chunkEnd
        }

        let samplerParams = llama_sampler_chain_default_params()
        guard let sampler = llama_sampler_chain_init(samplerParams) else {
            throw QwenGenerationError.samplerCreationFailed
        }
        defer { llama_sampler_free(sampler) }
        llama_sampler_chain_add(sampler, llama_sampler_init_top_k(20))
        llama_sampler_chain_add(sampler, llama_sampler_init_top_p(0.8, 1))
        llama_sampler_chain_add(sampler, llama_sampler_init_temp(0.4))
        llama_sampler_chain_add(sampler, llama_sampler_init_dist(42))

        var outputBytes = [UInt8]()
        outputBytes.reserveCapacity(12_000)
        var position = Int32(promptTokens.count)
        let generationLimit = min(1250, 4608 - promptTokens.count - 1)

        for _ in 0..<generationLimit {
            let nextToken = llama_sampler_sample(sampler, context, -1)
            llama_sampler_accept(sampler, nextToken)
            if llama_vocab_is_eog(vocab, nextToken) { break }

            var pieceBuffer = [CChar](repeating: 0, count: 256)
            let pieceLength = llama_token_to_piece(
                vocab,
                nextToken,
                &pieceBuffer,
                Int32(pieceBuffer.count),
                0,
                false
            )
            if pieceLength > 0 {
                outputBytes.append(contentsOf: pieceBuffer.prefix(Int(pieceLength)).map { UInt8(bitPattern: $0) })
            } else if pieceLength < 0 {
                var largerBuffer = [CChar](repeating: 0, count: Int(-pieceLength) + 8)
                let retryLength = llama_token_to_piece(
                    vocab,
                    nextToken,
                    &largerBuffer,
                    Int32(largerBuffer.count),
                    0,
                    false
                )
                if retryLength > 0 {
                    outputBytes.append(contentsOf: largerBuffer.prefix(Int(retryLength)).map { UInt8(bitPattern: $0) })
                }
            }

            batch.n_tokens = 1
            batch.token[0] = nextToken
            batch.pos[0] = position
            batch.n_seq_id[0] = 1
            if let seqIDs = batch.seq_id, let seqID = seqIDs[0] {
                seqID[0] = 0
            }
            batch.logits[0] = 1
            guard llama_decode(context, batch) == 0 else {
                throw QwenGenerationError.generationFailed
            }
            position += 1
        }

        let result = String(decoding: outputBytes, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty else { throw QwenGenerationError.emptyResponse }
        return result
    }
}

enum QwenGenerationError: LocalizedError {
    case modelLoadFailed
    case contextCreationFailed
    case tokenizationFailed
    case promptTooLong
    case promptEvaluationFailed
    case samplerCreationFailed
    case generationFailed
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .modelLoadFailed: return "Не удалось загрузить Qwen. Проверь файл модели и свободную память устройства."
        case .contextCreationFailed: return "Не удалось выделить память для контекста Qwen. Закрой другие приложения и попробуй снова."
        case .tokenizationFailed: return "Не удалось подготовить запрос к модели."
        case .promptTooLong: return "Слишком много данных для одного отчёта."
        case .promptEvaluationFailed: return "Модель не смогла обработать входные данные."
        case .samplerCreationFailed: return "Не удалось инициализировать генератор текста."
        case .generationFailed: return "Во время генерации отчёта произошла ошибка."
        case .emptyResponse: return "Qwen вернула пустой ответ. Попробуй сформировать отчёт ещё раз."
        }
    }
}

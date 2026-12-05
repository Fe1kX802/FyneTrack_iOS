import Foundation



enum SyncEntityKind: String, Codable {
    case plannedExpense
    case actualExpense
}



struct SyncChange: Codable, Equatable, Identifiable {
    let id: String
    let entityKind: SyncEntityKind
    let entityID: UUID
    let revision: Int64
    let modifiedAt: Date
    let originDeviceID: String
    let isDeleted: Bool
    let payload: Data?

    init(
        entityKind: SyncEntityKind,
        entityID: UUID,
        revision: Int64,
        modifiedAt: Date = .now,
        originDeviceID: String,
        isDeleted: Bool = false,
        payload: Data? = nil
    ) {
        self.id = "\(entityKind.rawValue).\(entityID.uuidString.lowercased())"
        self.entityKind = entityKind
        self.entityID = entityID
        self.revision = revision
        self.modifiedAt = modifiedAt
        self.originDeviceID = originDeviceID
        self.isDeleted = isDeleted
        self.payload = isDeleted ? nil : payload
    }
}

struct SyncCursor: Codable, Equatable {
    var token: Data?
    var lastSuccessfulSyncAt: Date?
}

enum SyncAvailability: Equatable {
    case notConfigured
    case unavailable
    case ready
}

struct SyncBatch: Equatable {
    let changes: [SyncChange]
    let nextCursor: SyncCursor
}

enum SyncProviderError: Error {
    case notConfigured
    case accountUnavailable
    case invalidChange(String)
    case transport(Error)
}



protocol ExpenseSyncProvider {
    var availability: SyncAvailability { get async }
    func fetchChanges(after cursor: SyncCursor) async throws -> SyncBatch
    func pushChanges(_ changes: [SyncChange]) async throws
}



enum SyncConflictPolicy {
    static func preferred(_ lhs: SyncChange, over rhs: SyncChange) -> Bool {
        if lhs.revision != rhs.revision { return lhs.revision > rhs.revision }
        if lhs.modifiedAt != rhs.modifiedAt { return lhs.modifiedAt > rhs.modifiedAt }
        return lhs.originDeviceID > rhs.originDeviceID
    }
}

enum SyncPayloadCodec {
    static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(type, from: data)
    }
}

import Foundation

/// One notification this Mac app was actually given. Nothing here is fetched
/// from a server. The same delivery can arrive twice (remote-notification
/// callback and Notification Center); those collapse into one row.
struct ReceivedNotice: Codable, Equatable, Identifiable {
    var id: String
    var requestIdentifier: String?
    var fingerprint: String
    var title: String
    var subtitle: String
    var body: String
    var group: String?
    /// http or https link from the payload. Other schemes are not stored.
    var url: String? = nil
    var receivedAt: Date
}

enum ReceivedUserInfo {
    /// Flattens string-keyed dictionaries, including nested `aps` payloads.
    static func normalize(_ raw: [AnyHashable: Any]) -> [String: Any] {
        var result: [String: Any] = [:]
        for (key, value) in raw {
            guard let name = key as? String else { continue }
            result[name] = normalizeValue(value)
        }
        return result
    }

    private static func normalizeValue(_ value: Any) -> Any {
        guard let child = stringKeyed(value) else {
            return value
        }
        var nested: [String: Any] = [:]
        for (key, nestedValue) in child {
            nested[key] = normalizeValue(nestedValue)
        }
        return nested
    }

    private static func stringKeyed(_ value: Any) -> [String: Any]? {
        if let child = value as? [String: Any] {
            return child
        }
        guard let child = value as? [AnyHashable: Any] else {
            return nil
        }
        var result: [String: Any] = [:]
        for (key, nested) in child {
            guard let name = key as? String else { continue }
            result[name] = nested
        }
        return result
    }
}

enum ReceivedNoticeDraft {
    /// `contentTitle` / `contentBody` are the text the system is showing.
    /// Payload fields fill the gaps. A push with no visible text is ignored.
    static func make(
        userInfo: [String: Any],
        requestIdentifier: String?,
        contentTitle: String,
        contentSubtitle: String,
        contentBody: String,
        receivedAt: Date
    ) -> ReceivedNotice? {
        let alert = alertFields(userInfo)
        let title = nonempty(contentTitle) ?? alert.title ?? nonemptyAny(userInfo["title"]) ?? ""
        let subtitle = nonempty(contentSubtitle) ?? alert.subtitle ?? nonemptyAny(userInfo["subtitle"]) ?? ""
        let body = nonempty(contentBody) ?? alert.body ?? nonemptyAny(userInfo["body"]) ?? ""
        guard !title.isEmpty || !subtitle.isEmpty || !body.isEmpty else {
            return nil
        }
        let group = nonemptyAny(userInfo["group"])
        let link = NoticeLink.openableURL(from: nonemptyAny(userInfo["url"]))?.absoluteString
        let payloadID = nonemptyAny(userInfo["id"])
        let requestID = nonempty(requestIdentifier)
        let fingerprint = fingerprint(title: title, subtitle: subtitle, body: body, group: group)
        let id: String
        if let payloadID {
            id = "bark:\(payloadID)"
        } else if let requestID {
            id = "req:\(requestID)"
        } else {
            id = "fp:\(fingerprint):\(Int(receivedAt.timeIntervalSince1970.rounded()))"
        }
        return ReceivedNotice(
            id: id,
            requestIdentifier: requestID,
            fingerprint: fingerprint,
            title: title,
            subtitle: subtitle,
            body: body,
            group: group,
            url: link,
            receivedAt: receivedAt
        )
    }

    static func fingerprint(title: String, subtitle: String, body: String, group: String?) -> String {
        let raw = [title, subtitle, body, group ?? ""].joined(separator: "\u{1e}")
        var hash: UInt64 = 5381
        for byte in raw.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return String(hash, radix: 16)
    }

    private static func alertFields(_ userInfo: [String: Any]) -> (title: String?, subtitle: String?, body: String?) {
        guard let aps = userInfo["aps"] as? [String: Any] else {
            return (nil, nil, nil)
        }
        let alert = aps["alert"]
        if let text = nonemptyAny(alert) {
            return (nil, nil, text)
        }
        guard let fields = alert as? [String: Any] else {
            return (nil, nil, nil)
        }
        return (nonemptyAny(fields["title"]), nonemptyAny(fields["subtitle"]), nonemptyAny(fields["body"]))
    }

    private static func nonempty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func nonemptyAny(_ value: Any?) -> String? {
        guard let text = value as? String else { return nil }
        return nonempty(text)
    }
}

/// JSON file of received notices, newest first. Safe to call from the
/// notification callbacks and the main thread.
final class ReceivedHistoryStore {
    static let capacity = 500
    static let duplicateWindow: TimeInterval = 5

    private let fileURL: URL
    private let lock = NSLock()
    private var items: [ReceivedNotice]

    init(fileURL: URL) {
        self.fileURL = fileURL
        items = Self.load(from: fileURL)
    }

    static func defaultFileURL() -> URL {
        HistoryLocation.resolvedFileURL()
    }

    func snapshot() -> [ReceivedNotice] {
        lock.lock()
        defer { lock.unlock() }
        return items
    }

    /// Returns whether the saved list changed.
    @discardableResult
    func record(_ notice: ReceivedNotice) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if let index = items.firstIndex(where: { Self.sameDelivery($0, notice) }) {
            let merged = Self.merge(items[index], notice)
            guard merged != items[index] else {
                return false
            }
            items[index] = merged
        } else {
            items.append(notice)
        }
        items.sort(by: Self.newestFirst)
        if items.count > Self.capacity {
            items.removeLast(items.count - Self.capacity)
        }
        persist(items)
        return true
    }

    func delete(id: String) {
        delete(ids: [id])
    }

    func delete(ids: Set<String>) {
        guard !ids.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        let before = items.count
        items.removeAll { ids.contains($0.id) }
        guard items.count != before else { return }
        persist(items)
    }

    func clear() {
        lock.lock()
        defer { lock.unlock() }
        guard !items.isEmpty else { return }
        items = []
        persist(items)
    }

    func exportData() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(Snapshot(version: 1, items: snapshot()))
    }

    /// Returns how many rows were new, or nil when the file is not a history export.
    func importData(_ data: Data) -> Int? {
        guard let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return nil
        }
        var added = 0
        for item in snapshot.items {
            if record(item) {
                added += 1
            }
        }
        return added
    }

    static func sameDelivery(_ existing: ReceivedNotice, _ incoming: ReceivedNotice) -> Bool {
        if existing.id == incoming.id {
            return true
        }
        if let left = existing.requestIdentifier, let right = incoming.requestIdentifier, left == right {
            return true
        }
        if existing.id.hasPrefix("bark:") && incoming.id.hasPrefix("bark:") {
            return false
        }
        guard existing.fingerprint == incoming.fingerprint else {
            return false
        }
        return abs(existing.receivedAt.timeIntervalSince(incoming.receivedAt)) <= duplicateWindow
    }

    static func merge(_ existing: ReceivedNotice, _ incoming: ReceivedNotice) -> ReceivedNotice {
        var merged = existing
        let replaces = existing.id == incoming.id && existing.id.hasPrefix("bark:")
        if merged.requestIdentifier == nil {
            merged.requestIdentifier = incoming.requestIdentifier
        }
        if incoming.id.hasPrefix("bark:") && !merged.id.hasPrefix("bark:") {
            merged.id = incoming.id
        }
        let overwrite = replaces || incoming.requestIdentifier != nil
        merged.title = prefer(merged.title, incoming.title, replace: overwrite)
        merged.subtitle = prefer(merged.subtitle, incoming.subtitle, replace: overwrite)
        merged.body = prefer(merged.body, incoming.body, replace: overwrite)
        if replaces {
            merged.group = incoming.group ?? merged.group
            merged.url = incoming.url ?? merged.url
        } else if merged.group == nil {
            merged.group = incoming.group
        }
        if merged.url == nil {
            merged.url = incoming.url
        }
        if incoming.receivedAt > merged.receivedAt {
            merged.receivedAt = incoming.receivedAt
        }
        merged.fingerprint = ReceivedNoticeDraft.fingerprint(
            title: merged.title,
            subtitle: merged.subtitle,
            body: merged.body,
            group: merged.group
        )
        return merged
    }

    private static func prefer(_ current: String, _ next: String, replace: Bool) -> String {
        if replace && !next.isEmpty {
            return next
        }
        if current.isEmpty {
            return next
        }
        return current
    }

    private static func newestFirst(_ lhs: ReceivedNotice, _ rhs: ReceivedNotice) -> Bool {
        if lhs.receivedAt != rhs.receivedAt {
            return lhs.receivedAt > rhs.receivedAt
        }
        return lhs.id < rhs.id
    }

    private static func load(from fileURL: URL) -> [ReceivedNotice] {
        guard let data = try? Data(contentsOf: fileURL),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return []
        }
        return snapshot.items.sorted(by: newestFirst)
    }

    private func persist(_ items: [ReceivedNotice]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(Snapshot(version: 1, items: items)) else {
            return
        }
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: fileURL, options: .atomic)
    }
}

private struct Snapshot: Codable {
    var version: Int
    var items: [ReceivedNotice]
}

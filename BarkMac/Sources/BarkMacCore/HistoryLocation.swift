import Foundation

/// Where received notices are stored.
///
/// A signed build with an app group reads `BarkMacAppGroup` from Info.plist and
/// uses that container, so the widget extension can read the same file. An
/// unsigned build has no app group, so the file stays in Application Support.
enum HistoryLocation {
    static let fallbackGroupIdentifier = "group.me.yuanx.BarkMac"
    static let fileName = "received-notifications.json"
    static let infoKey = "BarkMacAppGroup"

    static func groupIdentifier(in bundle: Bundle) -> String {
        guard let raw = bundle.object(forInfoDictionaryKey: infoKey) as? String else {
            return fallbackGroupIdentifier
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.contains("$(") {
            return fallbackGroupIdentifier
        }
        return trimmed
    }

    static func applicationSupportDirectory(_ fileManager: FileManager = .default) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base.appendingPathComponent("BarkMac", isDirectory: true)
    }

    static func fileURL(groupContainer: URL?, applicationSupportDirectory: URL) -> URL {
        let directory = groupContainer ?? applicationSupportDirectory
        return directory.appendingPathComponent(fileName)
    }

    /// Copies the Application Support file into the shared container once.
    /// Does not replace a file the container already has.
    @discardableResult
    static func migrateIfNeeded(from legacy: URL, to shared: URL, fileManager: FileManager = .default) -> Bool {
        guard legacy.standardizedFileURL != shared.standardizedFileURL else {
            return false
        }
        guard !fileManager.fileExists(atPath: shared.path) else {
            return false
        }
        guard fileManager.fileExists(atPath: legacy.path) else {
            return false
        }
        do {
            try fileManager.createDirectory(
                at: shared.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try fileManager.copyItem(at: legacy, to: shared)
            return true
        } catch {
            return false
        }
    }

    static func resolvedFileURL(fileManager: FileManager = .default, bundle: Bundle = .main) -> URL {
        let support = applicationSupportDirectory(fileManager)
        let legacy = fileURL(groupContainer: nil, applicationSupportDirectory: support)
        let group = groupContainer(
            fileManager: fileManager,
            identifier: groupIdentifier(in: bundle)
        )
        let chosen = fileURL(groupContainer: group, applicationSupportDirectory: support)
        if group != nil {
            migrateIfNeeded(from: legacy, to: chosen, fileManager: fileManager)
        }
        return chosen
    }

    private static func groupContainer(fileManager: FileManager, identifier: String) -> URL? {
        #if os(macOS)
        return fileManager.containerURL(forSecurityApplicationGroupIdentifier: identifier)
        #else
        _ = (fileManager, identifier)
        return nil
        #endif
    }
}

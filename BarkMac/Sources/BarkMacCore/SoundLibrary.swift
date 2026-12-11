import Foundation

/// Custom notification sounds copied into a directory this app controls.
enum SoundLibrary {
    /// Preset names shipped with the original Bark app, without the `.caf` suffix.
    static let presetNames = [
        "alarm", "anticipate", "bell", "birdsong", "bloom", "calypso", "chime", "choo",
        "descent", "electronic", "fanfare", "glass", "gotosleep", "healthnotification",
        "horn", "ladder", "mailsent", "minuet", "multiwayinvitation", "newmail",
        "newsflash", "noir", "paymentsuccess", "shake", "sherwoodforest", "silence",
        "spell", "suspense", "telegraph", "tiptoes", "typewriters", "update"
    ]

    static let allowedExtensions = ["caf", "aiff", "wav"]

    static func isAllowedFile(_ url: URL) -> Bool {
        allowedExtensions.contains(url.pathExtension.lowercased())
    }

    /// Turns a payload `sound` into a file name. A name with no extension gets `.caf`.
    static func fileName(forPayloadSound sound: String) -> String? {
        let trimmed = sound.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("/"), !trimmed.contains("..") else {
            return nil
        }
        if (trimmed as NSString).pathExtension.isEmpty {
            return trimmed + ".caf"
        }
        return trimmed
    }

    static func names(in directory: URL, fileManager: FileManager = .default) -> [String] {
        guard let found = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return []
        }
        return found
            .filter { isAllowedFile($0) }
            .map(\.lastPathComponent)
            .sorted()
    }

    static func install(from source: URL, into directory: URL, fileManager: FileManager = .default) throws -> String {
        guard isAllowedFile(source) else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        let name = source.lastPathComponent
        guard fileName(forPayloadSound: name) != nil else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent(name)
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: source, to: destination)
        return name
    }

    static func remove(name: String, from directory: URL, fileManager: FileManager = .default) {
        guard let safe = fileName(forPayloadSound: name), safe == name || name.hasSuffix(".caf") else {
            return
        }
        let url = directory.appendingPathComponent(name)
        try? fileManager.removeItem(at: url)
    }

    static func existingFile(named payloadSound: String, in directory: URL, fileManager: FileManager = .default) -> URL? {
        guard let name = fileName(forPayloadSound: payloadSound) else { return nil }
        let url = directory.appendingPathComponent(name)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        return url
    }
}

/// Which sound an incoming notification should use.
enum NotificationSoundChoice: Equatable {
    /// The push named a sound. That name wins over the saved preset.
    case payload(String)
    /// No push sound. Use the preset this Mac selected.
    case preset(String)
    case system

    /// Top-level `sound`, or `aps.sound` when it is a name or a `{ "name": ... }` dictionary.
    static func payloadName(in fields: [String: Any]) -> String? {
        if let sound = fields["sound"] as? String { return sound }
        guard let aps = fields["aps"] as? [String: Any] else { return nil }
        if let sound = aps["sound"] as? String { return sound }
        if let sound = aps["sound"] as? [String: Any] { return sound["name"] as? String }
        return nil
    }

    static func choose(payloadSound: String?, savedPreset: String?) -> NotificationSoundChoice {
        let payload = payloadSound?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !payload.isEmpty, payload.lowercased() != "default" {
            return .payload(payload)
        }
        let saved = savedPreset?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if SoundLibrary.presetNames.contains(saved) {
            return .preset(saved)
        }
        return .system
    }
}

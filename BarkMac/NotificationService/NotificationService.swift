import Foundation
import UserNotifications

/// Decrypts and applies a custom sound before the banner is shown.
/// History is written only when this extension can see the shared container.
final class NotificationService: UNNotificationServiceExtension {
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttempt: UNMutableNotificationContent?

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        self.contentHandler = contentHandler
        guard let content = request.content.mutableCopy() as? UNMutableNotificationContent else {
            contentHandler(request.content)
            return
        }
        bestAttempt = content
        let settings = Self.sharedSettings()
        let original = ReceivedUserInfo.normalize(content.userInfo)
        let processed = PushDecryptor.applying(userInfo: original, settings: settings?.crypto)
        content.userInfo = processed
        if let title = processed["title"] as? String, !title.isEmpty {
            content.title = title
        }
        if let subtitle = processed["subtitle"] as? String {
            content.subtitle = subtitle
        }
        if let body = processed["body"] as? String, !body.isEmpty {
            content.body = body
        }
        if let group = processed["group"] as? String, !group.isEmpty {
            content.threadIdentifier = group
        }
        let payloadSound = NotificationSoundChoice.payloadName(in: processed)
        switch NotificationSoundChoice.choose(payloadSound: payloadSound, savedPreset: settings?.notificationSound) {
        case let .payload(sound):
            if let container = Self.groupContainer() {
                let directory = container.appendingPathComponent("Library/Sounds", isDirectory: true)
                if SoundLibrary.existingFile(named: sound, in: directory) != nil,
                   let name = SoundLibrary.fileName(forPayloadSound: sound) {
                    content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: name))
                }
            }
        case let .preset(name):
            content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: name + ".caf"))
        case .system:
            break
        }
        let flag = processed["isarchive"] as? String ?? original["isarchive"] as? String
        if let container = Self.groupContainer(),
           ArchivePolicy.shouldStore(preferenceOn: settings?.archiveReceived ?? true, payloadFlag: flag),
           let notice = ReceivedNoticeDraft.make(
               userInfo: processed,
               requestIdentifier: request.identifier,
               contentTitle: "",
               contentSubtitle: "",
               contentBody: "",
               receivedAt: Date()
           ) {
            let file = HistoryLocation.fileURL(groupContainer: container, applicationSupportDirectory: container)
            _ = ReceivedHistoryStore(fileURL: file).record(notice)
        }
        bestAttempt = content
        contentHandler(content)
    }

    override func serviceExtensionTimeWillExpire() {
        if let contentHandler, let bestAttempt {
            contentHandler(bestAttempt)
        }
    }

    private static func groupContainer() -> URL? {
        let identifier = HistoryLocation.groupIdentifier(in: .main)
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }

    private static func sharedSettings() -> SharedSettingsFile? {
        guard let container = groupContainer() else { return nil }
        let url = container.appendingPathComponent("shared-settings.json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(SharedSettingsFile.self, from: data)
    }
}

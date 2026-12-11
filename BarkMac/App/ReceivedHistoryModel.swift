import Combine
import Foundation
import UserNotifications
import WidgetKit

/// Publishes notices captured from the system. The store is the record of
/// what was delivered; this type only forwards those callbacks onto the main thread.
final class ReceivedHistoryModel: ObservableObject {
    @Published private(set) var items: [ReceivedNotice] = []
    private let store: ReceivedHistoryStore

    init(store: ReceivedHistoryStore) {
        self.store = store
        items = store.snapshot()
    }

    /// `NSApplicationDelegate` remote-notification callback. No banner text
    /// is attached yet, so the payload supplies the title and body.
    @discardableResult
    func recordRemote(_ userInfo: [AnyHashable: Any], receivedAt: Date = Date()) -> Bool {
        record(
            userInfo: userInfo,
            requestIdentifier: nil,
            contentTitle: "",
            contentSubtitle: "",
            contentBody: "",
            receivedAt: receivedAt
        )
    }

    func record(notification: UNNotification) {
        let content = notification.request.content
        _ = record(
            userInfo: content.userInfo,
            requestIdentifier: notification.request.identifier,
            contentTitle: content.title,
            contentSubtitle: content.subtitle,
            contentBody: content.body,
            receivedAt: notification.date
        )
    }

    /// Notifications still sitting in Notification Center. Dismissed ones are gone.
    func importDelivered() {
        UNUserNotificationCenter.current().getDeliveredNotifications { [weak self] notifications in
            guard let self else { return }
            for notification in notifications {
                self.record(notification: notification)
            }
        }
    }

    func delete(id: String) {
        delete(ids: [id])
    }

    func delete(ids: Set<String>) {
        store.delete(ids: ids)
        publish()
    }

    func clear() {
        store.clear()
        publish()
    }

    @discardableResult
    private func record(
        userInfo: [AnyHashable: Any],
        requestIdentifier: String?,
        contentTitle: String,
        contentSubtitle: String,
        contentBody: String,
        receivedAt: Date
    ) -> Bool {
        let normalized = ReceivedUserInfo.normalize(userInfo)
        let archiveOn = Self.archivePreference()
        let flag = normalized["isarchive"] as? String
        guard ArchivePolicy.shouldStore(preferenceOn: archiveOn, payloadFlag: flag) else {
            return false
        }
        let processed = PushDecryptor.applying(userInfo: normalized, settings: Self.cryptoSettings())
        let decrypted = normalized["ciphertext"] != nil
        guard let notice = ReceivedNoticeDraft.make(
            userInfo: processed,
            requestIdentifier: requestIdentifier,
            contentTitle: decrypted ? "" : contentTitle,
            contentSubtitle: decrypted ? "" : contentSubtitle,
            contentBody: decrypted ? "" : contentBody,
            receivedAt: receivedAt
        ) else {
            return false
        }
        if store.record(notice) {
            publish()
        }
        return true
    }

    func exportData() -> Data? {
        store.exportData()
    }

    func importData(_ data: Data) -> Int? {
        let count = store.importData(data)
        if count != nil {
            publish()
        }
        return count
    }

    private static func archivePreference() -> Bool {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: AppStorageKeys.archiveReceived) != nil else {
            return ArchivePolicy.defaultOn
        }
        return defaults.bool(forKey: AppStorageKeys.archiveReceived)
    }

    private static func cryptoSettings() -> CryptoSettings? {
        guard let data = UserDefaults.standard.data(forKey: AppStorageKeys.cryptoSettings),
              let settings = try? JSONDecoder().decode(CryptoSettings.self, from: data),
              settings.problem() == nil else {
            return nil
        }
        return settings
    }

    private func publish() {
        let apply = {
            self.items = self.store.snapshot()
            WidgetCenter.shared.reloadAllTimelines()
        }
        if Thread.isMainThread {
            apply()
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }
}

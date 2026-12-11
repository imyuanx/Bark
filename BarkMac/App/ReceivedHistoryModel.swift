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
        store.delete(id: id)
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
        guard let notice = ReceivedNoticeDraft.make(
            userInfo: ReceivedUserInfo.normalize(userInfo),
            requestIdentifier: requestIdentifier,
            contentTitle: contentTitle,
            contentSubtitle: contentSubtitle,
            contentBody: contentBody,
            receivedAt: receivedAt
        ) else {
            return false
        }
        if store.record(notice) {
            publish()
        }
        return true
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

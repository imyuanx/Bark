import UserNotifications

/// Compiled into the native macOS app target. This is not an installed
/// Notification Service Extension, and nothing here observes a system launch.
enum MacNotificationSDKProbe {
    static let extensionPointIdentifier = "com.apple.usernotifications.service"

    static var summary: String {
        if #available(macOS 10.14, *) {
            _ = MacNotificationServiceCompileProbe.self
            return "只确认这个类能编译。没有安装扩展，也没有看到系统调用它。"
        }
        return "这个部署版本看不到 UNNotificationServiceExtension。"
    }
}

@available(macOS 10.14, *)
final class MacNotificationServiceCompileProbe: UNNotificationServiceExtension {
    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        contentHandler(request.content)
    }

    override func serviceExtensionTimeWillExpire() {}
}

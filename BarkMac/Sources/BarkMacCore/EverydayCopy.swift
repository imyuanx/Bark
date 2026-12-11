import Foundation

/// Short strings for the window and menu. Diagnostic stage lines stay elsewhere.
enum EverydayCopy {
    static let noKey = "还没有设备密钥"
    static let keyNeedsServer = "已有设备密钥。换一个可用的服务器后即可复制链接。"
    static let noMessages = "还没有消息"
    static let advancedHint = "默认全部关闭，启动时不会注册。"
    static let officialServer = "这是官方服务器，这台 Mac 不会向它注册。"
    static let stayResident = "关闭窗口后留在菜单栏"
    static let showDock = "在 Dock 中显示"
    static let launchAtLogin = "登录时打开"
    static let launchAtLoginNeedsSystem = "请到系统设置里允许登录时打开"
    static let openLink = "打开链接"
    static let copyText = "复制"
    static let archiveReceived = "保存收到的通知"
    static let savedServers = "已保存的服务器"
    static let noSavedServers = "保存后会出现在这里"
    static let currentServer = "当前服务器"
    static let serverSaveHint = "保存后加入下面的列表，并切换到这台服务器。"
    static let removeServer = "移除"
    static let inUse = "使用中"
    static let useServer = "使用"
    static let addServer = "添加服务器"
    static let activePushLink = "这台服务器的推送链接"
    static let removeActiveServer = "要移除正在使用的服务器吗？"
    static let removeActiveServerNote = "移除后将不再使用它。"
    static let noServers = "还没有服务器"
    static let encryptionSection = "加密"
    static let algorithmField = "算法"
    static let modeField = "模式"
    static let paddingField = "填充"
    static let cryptoKeyField = "密钥"
    static let ivField = "初始向量"
    static let soundsSection = "提示音"
    static let builtinSounds = "内置提示音"
    static let mySounds = "我的提示音"
    static let playSound = "播放"
    static let addSound = "添加提示音"
    static let done = "完成"
    static let backupSection = "备份"
    static let exportMessages = "导出"
    static let importMessages = "导入"
    static let importFailed = "没能导入"
    static let aboutSection = "关于"
    static let versionField = "版本"
    static let deviceTokenField = "设备令牌"
    static let noDeviceToken = "还没有"
    static let paddingNone = "无填充"
    static let enableNotifications = "开启通知"
    static let notificationsEnabled = "已开启"
    static let notificationsOn = "通知已开启"
    static let notificationsDenied = "系统已拒绝通知。请到系统设置里打开。"
    static let openNotificationSettings = "打开通知设置"
    static let save = "保存"
    static let clear = "清除"
    static let copyLink = "复制推送链接"
    static let copied = "已复制"
    static let exported = "已导出"
    static let imported = "已导入"
    static let exportFailed = "没能导出"
    static let noSounds = "还没有提示音"
    static let advanced = "高级"
    static let openWindow = "打开窗口"
    static let openMessages = "打开消息"
    static let settingsMenu = "设置…"
    static let quit = "退出"
    static let quitApp = "退出 Bark Mac"
    static let collapseHint = "再点一次收起"
    static let groupLabel = "分组："
    static let addressPlaceholder = "bark.example.com"
    static let serverField = "服务器"
    static let linkField = "推送链接"
    static let notificationField = "通知"
    static let historyTab = "消息"
    static let allMessages = "全部消息"
    static let deleteNotice = "删除"
    static let deleteOneConfirm = "要删除这条消息吗？"
    static let clearHistory = "清除全部"
    static let clearHistoryConfirm = "要清除全部消息吗？"

    static func deleteManyConfirm(_ count: Int) -> String {
        "要删除这 \(count) 条消息吗？"
    }
    static let cancel = "取消"
    static let receivedNotice = "一条通知"
    static let settingsTab = "设置"

    static func serverNotice(for address: String) -> String? {
        guard RegistrationPolicy.decision(forAddress: address).block == .officialServer else {
            return nil
        }
        return officialServer
    }

    /// Right-hand control on the 通知 row. Not the long status sentence.
    static func notificationButtonTitle(_ permissionName: String) -> String {
        switch permissionName {
        case "已允许":
            return notificationsEnabled
        case "已拒绝":
            return openNotificationSettings
        case "临时授权":
            return "临时授权"
        case "临时会话":
            return "临时会话"
        default:
            return enableNotifications
        }
    }

    static func notificationCaption(_ permissionName: String) -> String {
        switch permissionName {
        case "已允许":
            return notificationsOn
        case "已拒绝":
            return notificationsDenied
        case "临时授权":
            return "通知为临时授权"
        case "临时会话":
            return "通知只在这次会话里有效"
        case "正在读取":
            return "正在查看通知权限"
        default:
            return "还没有开启通知"
        }
    }

    /// One menu line. Official-server rejection wins, then a denied permission, then setup.
    static func menuStatus(permissionName: String, serverAddress: String, hasPushLink: Bool) -> String {
        if RegistrationPolicy.decision(forAddress: serverAddress).block == .officialServer {
            return "官方服务器不可用"
        }
        if permissionName == "已拒绝" {
            return "通知已被拒绝"
        }
        if serverAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "还没有服务器"
        }
        if !hasPushLink {
            return "还没有推送链接"
        }
        return "可以复制推送链接"
    }
}

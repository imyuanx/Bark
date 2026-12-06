import Foundation

struct RegistrationDecision: Equatable {
    enum Block: Equatable {
        case emptyAddress
        case officialServer
        case macosDeviceTypeNotAccepted
        /// The one self-hosted server approved to accept device_type=macos.
        case compatibleSelfHosted
    }

    /// True only for the approved self-hosted Mac server. A saved address is not a connection.
    let allowed: Bool
    let block: Block
    let deviceType: String

    var statusLine: String {
        switch block {
        case .emptyAddress:
            return "注册：未配置。注册已禁用，不会发送请求。"
        case .officialServer:
            return "注册：已禁用。不会向官方服务器发送注册。"
        case .macosDeviceTypeNotAccepted:
            return "地址：已保存。这个服务器不会自动注册。"
        case .compatibleSelfHosted:
            return "地址：已保存。这台自建服务器可以注册 Mac。"
        }
    }
}

enum RegistrationPolicy {
    static let deviceType = "macos"
    static let registerPath = "/register"
    /// Unknown servers are not registered just because the app launched.
    static let launchesRegistrationAutomatically = false
    /// Compared as a host string only. The app does not contact this host.
    static let officialHosts: Set<String> = ["api.day.app"]
    /// The user's self-hosted server that accepts device_type=macos.
    static let compatibleHosts: Set<String> = ["bark.yuanx.me"]

    static func isCompatibleSelfHosted(_ address: String) -> Bool {
        decision(forAddress: address).block == .compatibleSelfHosted
    }

    static func decision(forAddress address: String) -> RegistrationDecision {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let block: RegistrationDecision.Block
        if trimmed.isEmpty {
            block = .emptyAddress
        } else {
            let normalized: String
            switch AddressDraft.evaluate(trimmed) {
            case let .saved(value):
                normalized = value
            case .cleared:
                block = .emptyAddress
                return RegistrationDecision(allowed: false, block: block, deviceType: deviceType)
            case .rejected:
                block = .macosDeviceTypeNotAccepted
                return RegistrationDecision(allowed: false, block: block, deviceType: deviceType)
            }
            let host = URL(string: normalized)?.host?.lowercased() ?? ""
            if officialHosts.contains(host) {
                block = .officialServer
            } else if compatibleHosts.contains(host) {
                block = .compatibleSelfHosted
            } else {
                block = .macosDeviceTypeNotAccepted
            }
        }
        let allowed = block == .compatibleSelfHosted
        return RegistrationDecision(allowed: allowed, block: block, deviceType: deviceType)
    }
}

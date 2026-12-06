import AppKit

/// The only place that may call registerForRemoteNotifications.
enum APNsTokenClient {
    static func requestIfAllowed(userEnabled: Bool, signingAcknowledged: Bool) -> APNsTokenPolicy.Outcome {
        let outcome = APNsTokenPolicy.evaluate(
            APNsTokenPolicy.Input(userEnabled: userEnabled, signingAcknowledged: signingAcknowledged)
        )
        if case .allowed = outcome {
            NSApplication.shared.registerForRemoteNotifications()
        }
        return outcome
    }

    /// Approved self-hosted server only. Other addresses never reach this call.
    static func requestForCompatibleHost(_ address: String) -> Bool {
        guard RegistrationPolicy.isCompatibleSelfHosted(address) else {
            return false
        }
        NSApplication.shared.registerForRemoteNotifications()
        return true
    }
}

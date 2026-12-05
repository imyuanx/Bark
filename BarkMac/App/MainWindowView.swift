import AppKit
import SwiftUI

struct MainWindowView: View {
    @ObservedObject var model: AppModel
    let requestPermission: () -> Void
    @State private var copied = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                card(EverydayCopy.serverField) { serverBody }
                card(EverydayCopy.linkField) { linkBody }
                card(EverydayCopy.notificationField) { notificationBody }
                card(EverydayCopy.historyField) { historyBody }
                preferenceCard
                advancedCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(nsImage: NSImage(named: NSImage.applicationIconName) ?? NSImage())
                .resizable()
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Bark Mac")
                    .font(.system(size: 18, weight: .semibold))
                Text(EverydayCopy.purpose)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.bottom, 2)
    }

    private var serverBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("https://", text: $model.addressDraft)
                .textFieldStyle(.roundedBorder)
                .onSubmit { model.saveDraft() }
            HStack(spacing: 8) {
                Button(EverydayCopy.save) { model.saveDraft() }
                if !model.addressDraft.isEmpty || !model.serverAddress.isEmpty {
                    Button(EverydayCopy.clear, action: clearAddress)
                }
            }
            if let addressError = model.addressError {
                Text(addressError)
                    .font(.system(size: 12))
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let notice = serverNotice {
                Text(notice)
                    .font(.system(size: 12))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var linkBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let url = pushURL {
                Text(url)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                Button(copied ? EverydayCopy.copied : EverydayCopy.copyLink) {
                    copy(url)
                }
            } else if model.independentKey != nil {
                Text(EverydayCopy.keyNeedsServer)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(EverydayCopy.noKey)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var notificationBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(EverydayCopy.notificationCaption(model.permissionText))
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            if model.permissionText == "已拒绝" {
                Button(EverydayCopy.openNotificationSettings, action: openNotificationSettings)
            } else if model.permissionText != "已允许" {
                Button(EverydayCopy.enableNotifications, action: requestPermission)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
    }

    private var historyBody: some View {
        Group {
            if let latest = LocalHistory.latest() {
                Text(latest.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "一条通知" : latest.title)
                    .font(.system(size: 13))
                    .lineLimit(2)
            } else {
                Text(EverydayCopy.noMessages)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var preferenceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(EverydayCopy.stayResident, isOn: Binding(
                get: { model.stayResident },
                set: { model.setStayResident($0) }
            ))
            .macSwitchToggle()
            Divider()
            Toggle(EverydayCopy.showDock, isOn: Binding(
                get: { model.showDockIcon },
                set: { model.setShowDock($0) }
            ))
            .macSwitchToggle()
            if !model.statusNote.isEmpty {
                Text(model.statusNote)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var advancedCard: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) {
                Text(EverydayCopy.advancedHint)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                advancedToggle("已为这个应用打开推送", get: { model.signingAcknowledged }, set: model.setSigningAcknowledged)
                advancedToggle("允许获取推送令牌", get: { model.userEnabledAPNs }, set: model.setUserEnabledAPNs)
                advancedToggle("确认服务器接受 Mac", get: { model.backendMarkedCompatible }, set: model.setBackendMarkedCompatible)
                advancedToggle("允许向这台服务器注册", get: { model.userEnabledBackend }, set: model.setUserEnabledBackend)
                HStack(spacing: 8) {
                    Button("获取令牌") { model.requestAPNsToken() }
                    Button("注册") { model.runBackendRegistration() }
                }
                VStack(alignment: .leading, spacing: 4) {
                    diagnostic(model.stages.permissionLine)
                    diagnostic(model.stages.apnsLine)
                    diagnostic(model.stages.backendLine)
                    diagnostic(model.stages.deliveryLine)
                    diagnostic(model.registration.statusLine)
                    diagnostic(MacNotificationSDKProbe.summary)
                }
                .padding(.top, 4)
            }
            .padding(.top, 8)
        } label: {
            Text(EverydayCopy.advanced)
                .font(.system(size: 13, weight: .medium))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var serverNotice: String? {
        EverydayCopy.serverNotice(for: model.addressDraft) ?? EverydayCopy.serverNotice(for: model.serverAddress)
    }

    private var pushURL: String? {
        PushLink.copyableURL(baseAddress: model.serverAddress, independentKey: model.independentKey)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color(nsColor: .controlBackgroundColor))
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(cardBackground)
        }
    }

    private func advancedToggle(_ title: String, get: @escaping () -> Bool, set: @escaping (Bool) -> Void) -> some View {
        Toggle(title, isOn: Binding(get: get, set: set))
            .macSwitchToggle()
            .font(.system(size: 13))
    }

    private func diagnostic(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func clearAddress() {
        model.addressDraft = ""
        model.saveDraft()
    }

    private func copy(_ url: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(url, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            copied = false
        }
    }

    private func openNotificationSettings() {
        let raw: String
        if #available(macOS 13.0, *) {
            raw = "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        } else {
            raw = "x-apple.systempreferences:com.apple.preference.notifications"
        }
        guard let url = URL(string: raw) else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}

private extension View {
    @ViewBuilder
    func macSwitchToggle() -> some View {
        if #available(macOS 13.0, *) {
            self.toggleStyle(.switch)
        } else {
            self
        }
    }
}

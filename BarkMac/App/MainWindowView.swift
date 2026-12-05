import AppKit
import SwiftUI

private enum PreferenceTab: Hashable {
    case notifications
    case server
    case settings
}

struct MainWindowView: View {
    @ObservedObject var model: AppModel
    let requestPermission: () -> Void
    @State private var tab = PreferenceTab.notifications
    @State private var copied = false

    var body: some View {
        VStack(spacing: 0) {
            Picker(selection: $tab, label: Text(EverydayCopy.settingsTab)) {
                Text(EverydayCopy.notificationField).tag(PreferenceTab.notifications)
                Text(EverydayCopy.serverField).tag(PreferenceTab.server)
                Text(EverydayCopy.settingsTab).tag(PreferenceTab.settings)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 8)

            Divider()

            Group {
                switch tab {
                case .notifications:
                    notificationsForm
                case .server:
                    serverForm
                case .settings:
                    ScrollView {
                        settingsForm
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var notificationsForm: some View {
        Form {
            Section {
                Text(EverydayCopy.notificationCaption(model.permissionText))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if model.permissionText == "已拒绝" {
                    Button(EverydayCopy.openNotificationSettings, action: openNotificationSettings)
                } else if model.permissionText != "已允许" {
                    Button(EverydayCopy.enableNotifications, action: requestPermission)
                        .keyboardShortcut(.defaultAction)
                }
            }
            Section {
                historyLine
                    .frame(maxWidth: .infinity, alignment: .leading)
            } header: {
                Text(EverydayCopy.historyField)
            }
        }
        .macGroupedForm()
    }

    private var serverForm: some View {
        Form {
            Section {
                TextField("https://", text: $model.addressDraft)
                    .onSubmit { model.saveDraft() }
                HStack(spacing: 8) {
                    Button(EverydayCopy.save) { model.saveDraft() }
                        .keyboardShortcut(.defaultAction)
                    if !model.addressDraft.isEmpty || !model.serverAddress.isEmpty {
                        Button(EverydayCopy.clear, action: clearAddress)
                    }
                    Spacer(minLength: 0)
                }
                if let addressError = model.addressError {
                    Text(addressError)
                        .font(.callout)
                        .foregroundStyle(Color(nsColor: .systemRed))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let notice = serverNotice {
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Section {
                linkLine
            } header: {
                Text(EverydayCopy.linkField)
            }
        }
        .macGroupedForm()
    }

    private var settingsForm: some View {
        Form {
            Section {
                Toggle(EverydayCopy.stayResident, isOn: Binding(
                    get: { model.stayResident },
                    set: { model.setStayResident($0) }
                ))
                .macSwitchToggle()
                Toggle(EverydayCopy.showDock, isOn: Binding(
                    get: { model.showDockIcon },
                    set: { model.setShowDock($0) }
                ))
                .macSwitchToggle()
                if !model.statusNote.isEmpty {
                    Text(model.statusNote)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Section {
                DisclosureGroup(EverydayCopy.advanced) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(EverydayCopy.advancedHint)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        advancedToggle("已为这个应用打开推送", get: { model.signingAcknowledged }, set: model.setSigningAcknowledged)
                        advancedToggle("允许获取推送令牌", get: { model.userEnabledAPNs }, set: model.setUserEnabledAPNs)
                        advancedToggle("确认服务器接受 Mac", get: { model.backendMarkedCompatible }, set: model.setBackendMarkedCompatible)
                        advancedToggle("允许向这台服务器注册", get: { model.userEnabledBackend }, set: model.setUserEnabledBackend)
                        HStack(spacing: 8) {
                            Button("获取令牌") { model.requestAPNsToken() }
                            Button("注册") { model.runBackendRegistration() }
                            Spacer(minLength: 0)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            diagnostic(model.stages.permissionLine)
                            diagnostic(model.stages.apnsLine)
                            diagnostic(model.stages.backendLine)
                            diagnostic(model.stages.deliveryLine)
                            diagnostic(model.registration.statusLine)
                            diagnostic(MacNotificationSDKProbe.summary)
                        }
                    }
                    .padding(.top, 8)
                }
            }
        }
        .macGroupedForm()
    }

    @ViewBuilder
    private var historyLine: some View {
        if let latest = LocalHistory.latest() {
            Text(latest.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "一条通知" : latest.title)
                .lineLimit(2)
        } else {
            Text(EverydayCopy.noMessages)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var linkLine: some View {
        if let url = pushURL {
            VStack(alignment: .leading, spacing: 8) {
                Text(url)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(copied ? EverydayCopy.copied : EverydayCopy.copyLink) {
                    copy(url)
                }
            }
        } else if model.independentKey != nil {
            Text(EverydayCopy.keyNeedsServer)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(EverydayCopy.noKey)
                .foregroundStyle(.secondary)
        }
    }

    private var serverNotice: String? {
        EverydayCopy.serverNotice(for: model.addressDraft) ?? EverydayCopy.serverNotice(for: model.serverAddress)
    }

    private var pushURL: String? {
        PushLink.copyableURL(baseAddress: model.serverAddress, independentKey: model.independentKey)
    }

    private func advancedToggle(_ title: String, get: @escaping () -> Bool, set: @escaping (Bool) -> Void) -> some View {
        Toggle(title, isOn: Binding(get: get, set: set))
            .macSwitchToggle()
    }

    private func diagnostic(_ text: String) -> some View {
        Text(text)
            .font(.caption)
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
    func macGroupedForm() -> some View {
        if #available(macOS 13.0, *) {
            self.formStyle(.grouped)
        } else {
            self
        }
    }

    @ViewBuilder
    func macSwitchToggle() -> some View {
        if #available(macOS 13.0, *) {
            self.toggleStyle(.switch)
        } else {
            self
        }
    }
}

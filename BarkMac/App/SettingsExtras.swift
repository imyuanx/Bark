import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Encryption, sounds, backup, and version, laid out as grouped settings sections.
struct SettingsExtras: View {
    @ObservedObject var model: AppModel
    @ObservedObject var history: ReceivedHistoryModel
    @State private var backupNote = ""
    @State private var cryptoExpanded = false
    @State private var showSounds = false
    @State private var soundSheetHeight: CGFloat = 360

    var body: some View {
        Section {
            HStack(spacing: 8) {
                Text(EverydayCopy.encryptionSection)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Image(systemName: cryptoExpanded ? "chevron.down" : "chevron.forward")
                    .foregroundStyle(.secondary)
                    .imageScale(.small)
            }
            .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { cryptoExpanded.toggle() }
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(EverydayCopy.encryptionSection)
            if cryptoExpanded {
                Picker(EverydayCopy.algorithmField, selection: $model.crypto.algorithm) {
                    ForEach(CryptoSettings.algorithms, id: \.self) { Text($0) }
                }
                Picker(EverydayCopy.modeField, selection: $model.crypto.mode) {
                    ForEach(CryptoSettings.modes, id: \.self) { Text($0) }
                }
                Picker(EverydayCopy.paddingField, selection: $model.crypto.padding) {
                    Text("PKCS7").tag("pkcs7")
                    Text(EverydayCopy.paddingNone).tag("noPadding")
                }
                SecureField(EverydayCopy.cryptoKeyField, text: $model.crypto.key)
                TextField(EverydayCopy.ivField, text: $model.crypto.iv)
                HStack {
                    Button(EverydayCopy.save) { model.saveCrypto() }
                    if let note = model.cryptoNote, !note.isEmpty {
                        Text(note)
                            .font(.callout)
                            .foregroundStyle(Color(nsColor: .systemRed))
                    }
                }
            }
        }

        Section {
            HStack(spacing: 8) {
                Text(EverydayCopy.soundsSection)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward")
                    .foregroundStyle(.secondary)
                    .imageScale(.small)
            }
            .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                soundSheetHeight = Self.soundSheetLimit()
                showSounds = true
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(EverydayCopy.soundsSection)
        }
        .sheet(isPresented: $showSounds) {
            SoundLibrarySheet(model: model, maxHeight: soundSheetHeight)
        }

        Section {
            BackupActionRow(export: exportMessages, importMessages: importMessages)
            if !backupNote.isEmpty {
                Text(backupNote)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }

        Section {
            HStack {
                Text(EverydayCopy.versionField)
                Spacer()
                Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text(EverydayCopy.deviceTokenField)
                Spacer()
                Text(model.deviceTokenPreview.isEmpty ? EverydayCopy.noDeviceToken : model.deviceTokenPreview)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if model.copyableDeviceToken() != nil {
                    Button(EverydayCopy.copyText, action: copyToken)
                }
            }
        } header: {
            Text(EverydayCopy.aboutSection)
        }
    }

    private func exportMessages() {
        guard let data = history.exportData() else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "bark-messages.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            backupNote = EverydayCopy.exported
        } catch {
            backupNote = EverydayCopy.exportFailed
        }
    }

    private func importMessages() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url) else {
            backupNote = EverydayCopy.importFailed
            return
        }
        if history.importData(data) == nil {
            backupNote = EverydayCopy.importFailed
        } else {
            backupNote = EverydayCopy.imported
        }
    }

    /// Sheet height follows the settings window so the panel does not hang past it.
    private static func soundSheetLimit() -> CGFloat {
        let available = NSApp.keyWindow?.contentLayoutRect.height ?? 420
        return max(220, available - 16)
    }

    private func copyToken() {
        guard let token = model.copyableDeviceToken() else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(token, forType: .string)
    }
}

/// One AppKit row so a settings form does not turn the two buttons into two rows.
private struct BackupActionRow: NSViewRepresentable {
    var export: () -> Void
    var importMessages: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(export: export, importMessages: importMessages)
    }

    func makeNSView(context: Context) -> NSView {
        let leading = NSButton(
            title: EverydayCopy.exportMessages,
            target: context.coordinator,
            action: #selector(Coordinator.exportPressed)
        )
        let trailing = NSButton(
            title: EverydayCopy.importMessages,
            target: context.coordinator,
            action: #selector(Coordinator.importPressed)
        )
        leading.bezelStyle = .rounded
        trailing.bezelStyle = .rounded
        leading.setButtonType(.momentaryPushIn)
        trailing.setButtonType(.momentaryPushIn)
        let stack = NSStackView(views: [leading, trailing])
        stack.orientation = .horizontal
        stack.spacing = 8
        stack.alignment = .centerY
        return TrailingButtonRow(stack: stack)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.export = export
        context.coordinator.importMessages = importMessages
    }

    final class Coordinator: NSObject {
        var export: () -> Void
        var importMessages: () -> Void

        init(export: @escaping () -> Void, importMessages: @escaping () -> Void) {
            self.export = export
            self.importMessages = importMessages
        }

        @objc func exportPressed() { export() }
        @objc func importPressed() { importMessages() }
    }
}

/// Reports the button height. A plain NSView has no intrinsic size, so the form row would collapse.
private final class TrailingButtonRow: NSView {
    private let stack: NSStackView

    private let label: NSTextField

    init(stack: NSStackView) {
        self.stack = stack
        let label = NSTextField(labelWithString: EverydayCopy.backupSection)
        label.font = .systemFont(ofSize: NSFont.systemFontSize)
        label.textColor = .labelColor
        label.alignment = .left
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        self.label = label
        super.init(frame: .zero)
        stack.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        addSubview(stack)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: label.trailingAnchor, constant: 12)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        return nil
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: max(stack.fittingSize.height, 24))
    }
}

private struct SoundLibrarySheet: View {
    @ObservedObject var model: AppModel
    var maxHeight: CGFloat
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(EverydayCopy.soundsSection)
                    .font(.headline)
                Spacer()
                Button(EverydayCopy.done) { dismiss() }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            List {
                ForEach(SoundLibrary.presetNames, id: \.self) { name in
                    HStack(spacing: 8) {
                        Button {
                            model.setNotificationSound(name)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(model.notificationSound == name ? Color.accentColor : Color.clear)
                                    .accessibilityHidden(model.notificationSound != name)
                                Text(name)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(model.notificationSound == name ? .isSelected : [])
                        Button(EverydayCopy.playSound) {
                            SoundPlayback.playPreset(name)
                        }
                    }
                }
                Section {
                    if model.soundNames.isEmpty {
                        Text(EverydayCopy.noSounds)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(model.soundNames, id: \.self) { name in
                            HStack(spacing: 8) {
                                Text(name)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 8)
                                Button(EverydayCopy.playSound) {
                                    playCustom(name)
                                }
                                RedTitleButton(title: EverydayCopy.deleteNotice, bordered: true) {
                                    model.removeSound(name)
                                }
                            }
                        }
                    }
                } header: {
                    HStack(spacing: 8) {
                        Text(EverydayCopy.mySounds)
                        Spacer(minLength: 8)
                        Button(action: addSound) {
                            Image(systemName: "plus")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(EverydayCopy.addSound)
                    }
                }
            }
            .listStyle(.inset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 420, height: maxHeight)
    }

    private func playCustom(_ name: String) {
        guard let url = SoundLibrary.existingFile(named: name, in: model.soundsDirectory()) else {
            return
        }
        SoundPlayback.playFile(url)
    }

    private func addSound() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = SoundLibrary.allowedExtensions.compactMap { UTType(filenameExtension: $0) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.installSound(from: url)
    }
}

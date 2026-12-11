import SwiftUI
import WidgetKit

struct MessagesEntry: TimelineEntry {
    let date: Date
    let notices: [ReceivedNotice]
}

struct MessagesProvider: TimelineProvider {
    func placeholder(in context: Context) -> MessagesEntry {
        MessagesEntry(date: Date(), notices: [Self.preview])
    }

    func getSnapshot(in context: Context, completion: @escaping (MessagesEntry) -> Void) {
        if context.isPreview {
            completion(MessagesEntry(date: Date(), notices: [Self.preview]))
            return
        }
        completion(MessagesEntry(date: Date(), notices: load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MessagesEntry>) -> Void) {
        let entry = MessagesEntry(date: Date(), notices: load())
        let next = Date().addingTimeInterval(30 * 60)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func load() -> [ReceivedNotice] {
        let store = ReceivedHistoryStore(fileURL: HistoryLocation.resolvedFileURL())
        return Array(store.snapshot().prefix(6))
    }

    private static let preview = ReceivedNotice(
        id: "preview",
        requestIdentifier: nil,
        fingerprint: "preview",
        title: "一条通知",
        subtitle: "",
        body: "正文",
        group: nil,
        url: nil,
        receivedAt: Date()
    )
}

struct MessagesWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MessagesEntry

    var body: some View {
        let limit = rowLimit
        let notices = Array(entry.notices.prefix(limit))
        Group {
            if notices.isEmpty {
                Text("还没有消息")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 8) {
                    ForEach(Array(notices.enumerated()), id: \.element.id) { index, notice in
                        if index > 0 {
                            Divider().opacity(0.35)
                        }
                        MessageRow(notice: notice, compact: family == .systemSmall)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .widgetURL(URL(string: "barkmac://messages"))
    }

    private var rowLimit: Int {
        switch family {
        case .systemSmall:
            return 1
        case .systemMedium:
            return 3
        default:
            return 6
        }
    }
}

private struct MessageRow: View {
    let notice: ReceivedNotice
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(heading)
                    .font(compact ? .headline : .subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(timeLabel(notice.receivedAt))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if !notice.body.isEmpty {
                Text(notice.body)
                    .font(compact ? .caption : .caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(compact ? 3 : 1)
            }
            if let group = notice.group {
                Text(group)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func timeLabel(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    private var heading: String {
        if !notice.title.isEmpty { return notice.title }
        if !notice.subtitle.isEmpty { return notice.subtitle }
        return "一条通知"
    }
}

private struct WidgetBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 14.0, *) {
            content.containerBackground(.background, for: .widget)
        } else {
            content
        }
    }
}

struct MessagesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "me.yuanx.BarkMac.messages", provider: MessagesProvider()) { entry in
            MessagesWidgetView(entry: entry)
                .modifier(WidgetBackground())
        }
        .configurationDisplayName("消息")
        .description("最近收到的通知")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct BarkMacWidgets: WidgetBundle {
    var body: some Widget {
        MessagesWidget()
    }
}

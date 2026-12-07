import SwiftUI
import WidgetKit

// MARK: - Shared Palette & iOS 15+ Background Compatibility

private struct SaoWidgetPalette {
    let background: Color
    let cardSurface: Color
    let brand: Color
    let danger: Color
    let textPrimary: Color
    let textSecondary: Color
    let trackBackground: Color

    static func resolve(_ colorScheme: ColorScheme) -> SaoWidgetPalette {
        if colorScheme == .dark {
            return SaoWidgetPalette(
                background: Color(red: 0.08, green: 0.10, blue: 0.13),
                cardSurface: Color(red: 0.12, green: 0.15, blue: 0.19),
                brand: Color(red: 0.00, green: 0.85, blue: 0.76),
                danger: Color(red: 0.97, green: 0.44, blue: 0.44),
                textPrimary: Color(red: 0.94, green: 0.96, blue: 0.98),
                textSecondary: Color(red: 0.62, green: 0.68, blue: 0.75),
                trackBackground: Color.white.opacity(0.12)
            )
        }
        return SaoWidgetPalette(
            background: Color(red: 0.95, green: 0.97, blue: 0.98),
            cardSurface: Color.white,
            brand: Color(red: 0.00, green: 0.70, blue: 0.64),
            danger: Color(red: 0.90, green: 0.25, blue: 0.25),
            textPrimary: Color(red: 0.10, green: 0.14, blue: 0.19),
            textSecondary: Color(red: 0.42, green: 0.48, blue: 0.56),
            trackBackground: Color.black.opacity(0.08)
        )
    }
}

private struct SaoProgressBar: View {
    let value: Int
    let tint: Color
    let track: Color

    var body: some View {
        GeometryReader { geo in
            let fraction = CGFloat(max(0, min(100, value))) / 100.0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(track)
                Capsule()
                    .fill(tint)
                    .frame(width: max(4, geo.size.width * fraction))
            }
        }
        .frame(height: 6)
    }
}

private extension View {
    @ViewBuilder
    func komariWidgetBackground(_ color: Color) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(color, for: .widget)
        } else {
            background(color)
        }
    }
}

// MARK: - Cluster Overview Widget (SystemMedium)

struct ClusterOverviewEntry: TimelineEntry {
    let date: Date
    let title: String
    let online: String
    let offlineCount: Int
    let cpu: String
    let cpuInt: Int
    let speed: String
    let expiry: String
    let updated: String

    static func loadFromDefaults(date: Date = Date()) -> ClusterOverviewEntry {
        let store = KomariWidgetStore()
        return ClusterOverviewEntry(
            date: date,
            title: store.string(forKey: "cluster_title") ?? "Komari Monitor",
            online: store.string(forKey: "cluster_online") ?? "-- / -- 在线",
            offlineCount: store.integer(forKey: "cluster_offline_count") ?? 0,
            cpu: store.string(forKey: "cluster_cpu") ?? "0.0%",
            cpuInt: store.integer(forKey: "cluster_cpu_int") ?? 0,
            speed: store.string(forKey: "cluster_speed") ?? "↑ 0B/s  ↓ 0B/s",
            expiry: store.string(forKey: "cluster_expiry")
                ?? store.noDataMessage(fallback: "等待同步"),
            updated: store.string(forKey: "cluster_updated")
                ?? (store.hasGroupContainer ? "点击打开" : "App Group 不可用")
        )
    }

    static let placeholder = ClusterOverviewEntry(
        date: Date(),
        title: "Komari Monitor",
        online: "8 / 8 在线",
        offlineCount: 0,
        cpu: "24.5%",
        cpuInt: 25,
        speed: "↑ 12.4MB/s  ↓ 38.2MB/s",
        expiry: "状态健康",
        updated: "更新 12:00"
    )
}

struct ClusterOverviewProvider: TimelineProvider {
    func placeholder(in context: Context) -> ClusterOverviewEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (ClusterOverviewEntry) -> Void) {
        completion(context.isPreview ? .placeholder : .loadFromDefaults())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ClusterOverviewEntry>) -> Void) {
        let now = Date()
        KomariWidgetStore().writeProbe(source: "widget_cluster")
        let entry = ClusterOverviewEntry.loadFromDefaults(date: now)
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

struct ClusterOverviewWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: ClusterOverviewEntry

    var body: some View {
        let p = SaoWidgetPalette.resolve(colorScheme)
        let statusColor = entry.offlineCount > 0 ? p.danger : p.brand

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                Text(entry.title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(p.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text(entry.online)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundColor(statusColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(statusColor.opacity(0.14))
                    .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("集群平均 CPU")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(p.textSecondary)
                    Spacer()
                    Text(entry.cpu)
                        .font(.system(size: 12, weight: .bold).monospacedDigit())
                        .foregroundColor(p.textPrimary)
                }
                SaoProgressBar(value: entry.cpuInt, tint: p.brand, track: p.trackBackground)
            }

            Text(entry.speed)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundColor(p.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 0)

            HStack {
                Text(entry.expiry)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(entry.expiry.contains("临期") ? p.danger : p.textSecondary)
                Spacer()
                Text(entry.updated)
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundColor(p.textSecondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .komariWidgetBackground(p.background)
        .widgetURL(URL(string: "komari://overview?homeWidget"))
    }
}

struct ClusterOverviewWidget: Widget {
    let kind: String = "ClusterOverviewWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ClusterOverviewProvider()) { entry in
            ClusterOverviewWidgetView(entry: entry)
        }
        .configurationDisplayName("Komari 集群总览")
        .description("实时查看在线节点数、平均 CPU 与集群吞吐速率。")
        .supportedFamilies([.systemMedium])
    }
}

// MARK: - Single Node Status Widget (SystemSmall & SystemMedium)

struct NodeStatusEntry: TimelineEntry {
    let date: Date
    let uuid: String
    let name: String
    let status: String
    let online: Bool
    let cpuText: String
    let cpuInt: Int
    let ramText: String
    let ramInt: Int
    let speed: String
    let updated: String

    static func loadFromDefaults(date: Date = Date()) -> NodeStatusEntry {
        let store = KomariWidgetStore()
        return NodeStatusEntry(
            date: date,
            uuid: store.string(forKey: "node_uuid") ?? "",
            name: store.string(forKey: "node_name") ?? "未绑定节点",
            status: store.string(forKey: "node_status") ?? "待机",
            online: store.bool(forKey: "node_online") ?? false,
            cpuText: store.string(forKey: "node_cpu_text") ?? "--",
            cpuInt: store.integer(forKey: "node_cpu_int") ?? 0,
            ramText: store.string(forKey: "node_ram_text") ?? "--",
            ramInt: store.integer(forKey: "node_ram_int") ?? 0,
            speed: store.string(forKey: "node_speed")
                ?? store.noDataMessage(
                    fallback: store.hasGroupContainer ? "打开 APP 同步" : "App Group 不可用"
                ),
            updated: store.string(forKey: "node_updated") ?? "--:--"
        )
    }

    static let placeholder = NodeStatusEntry(
        date: Date(),
        uuid: "",
        name: "🇯🇵 Tokyo-01",
        status: "在线",
        online: true,
        cpuText: "18%",
        cpuInt: 18,
        ramText: "42%",
        ramInt: 42,
        speed: "↑ 2.1MB/s · ↓ 5.8MB/s",
        updated: "12:00"
    )
}

struct NodeStatusProvider: IntentTimelineProvider {
    func placeholder(in context: Context) -> NodeStatusEntry {
        .placeholder
    }

    func getSnapshot(
        for configuration: SelectNodeIntent,
        in context: Context,
        completion: @escaping (NodeStatusEntry) -> Void
    ) {
        guard !context.isPreview else {
            completion(.placeholder)
            return
        }

        let store = KomariWidgetStore()
        store.writeProbe(source: "widget_node_snapshot")
        let configuredUUID = configuration.node?.identifier
        store.writeProbe(
            source: "widget_node_snapshot",
            configuredUUID: configuredUUID
        )
        completion(entry(for: configuration, configuredUUID: configuredUUID))
    }

    func getTimeline(
        for configuration: SelectNodeIntent,
        in context: Context,
        completion: @escaping (Timeline<NodeStatusEntry>) -> Void
    ) {
        let store = KomariWidgetStore()
        store.writeProbe(source: "widget_node")
        let configuredUUID = configuration.node?.identifier
        store.writeProbe(source: "widget_node", configuredUUID: configuredUUID)
        let now = Date()
        let entry = entry(
            for: configuration,
            configuredUUID: configuredUUID,
            date: now
        )
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func entry(
        for configuration: SelectNodeIntent,
        configuredUUID: String?,
        date: Date = Date()
    ) -> NodeStatusEntry {
        let store = KomariWidgetStore()
        guard let uuid = configuredUUID else {
            return .loadFromDefaults(date: date)
        }

        if let node = store.nodes().first(where: { $0["uuid"] as? String == uuid }) {
            return NodeStatusEntry(
                date: date,
                uuid: uuid,
                name: node["name"] as? String ?? configuration.node?.displayString ?? "未找到",
                status: node["status"] as? String ?? "离线",
                online: node["online"] as? Bool ?? false,
                cpuText: node["cpu_text"] as? String ?? "--",
                cpuInt: node["cpu_int"] as? Int ?? 0,
                ramText: node["ram_text"] as? String ?? "--",
                ramInt: node["ram_int"] as? Int ?? 0,
                speed: node["speed"] as? String ?? "节点当前离线",
                updated: store.string(forKey: "node_updated") ?? "--:--"
            )
        }

        return NodeStatusEntry(
            date: date,
            uuid: "",
            name: configuration.node?.displayString ?? "未找到",
            status: "未找到",
            online: false,
            cpuText: "--",
            cpuInt: 0,
            ramText: "--",
            ramInt: 0,
            speed: "节点不在当前站点",
            updated: store.string(forKey: "node_updated") ?? "--:--"
        )
    }
}

struct NodeStatusWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: NodeStatusEntry

    private var deepLinkURL: URL? {
        if entry.uuid.isEmpty {
            return URL(string: "komari://overview?homeWidget")
        }
        let encoded = entry.uuid.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? entry.uuid
        return URL(string: "komari://node/\(encoded)?homeWidget")
    }

    var body: some View {
        let p = SaoWidgetPalette.resolve(colorScheme)
        let statusColor = entry.online ? p.brand : p.danger

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 4) {
                Text(entry.name)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(p.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(entry.status)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(statusColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("CPU")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(p.textSecondary)
                    Spacer()
                    Text(entry.cpuText)
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundColor(p.textPrimary)
                }
                SaoProgressBar(value: entry.cpuInt, tint: p.brand, track: p.trackBackground)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("内存")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(p.textSecondary)
                    Spacer()
                    Text(entry.ramText)
                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                        .foregroundColor(p.textPrimary)
                }
                SaoProgressBar(value: entry.ramInt, tint: p.brand.opacity(0.85), track: p.trackBackground)
            }

            Spacer(minLength: 0)

            HStack {
                Text(entry.speed)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundColor(p.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 2)
                Text(entry.updated)
                    .font(.system(size: 9.5).monospacedDigit())
                    .foregroundColor(p.textSecondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .komariWidgetBackground(p.background)
        .widgetURL(deepLinkURL)
    }
}

struct NodeStatusWidget: Widget {
    let kind: String = "NodeStatusWidget"

    var body: some WidgetConfiguration {
        IntentConfiguration(
            kind: kind,
            intent: SelectNodeIntent.self,
            provider: NodeStatusProvider()
        ) { entry in
            NodeStatusWidgetView(entry: entry)
        }
        .configurationDisplayName("Komari 单节点状态")
        .description("实时监控指定服务器的 CPU、内存与网络速率；长按「编辑小组件」可选择节点。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Widget Bundle Entry Point

@main
struct KomariWidgetBundle: WidgetBundle {
    var body: some Widget {
        ClusterOverviewWidget()
        NodeStatusWidget()
    }
}

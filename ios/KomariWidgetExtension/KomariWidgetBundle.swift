import Foundation
import SwiftUI
import WidgetKit
import UIKit

// MARK: - Shared Palette & iOS 15+ Background Compatibility

private struct SaoWidgetPalette {
    let background: Color
    let brand: Color
    let danger: Color
    let textPrimary: Color
    let textSecondary: Color
    let trackBackground: Color

    static func resolve(_ colorScheme: ColorScheme) -> SaoWidgetPalette {
        if colorScheme == .dark {
            return SaoWidgetPalette(
                background: Color(red: 0.11, green: 0.11, blue: 0.12),
                brand: green,
                danger: red,
                textPrimary: .white,
                textSecondary: Color(red: 0.62, green: 0.62, blue: 0.66),
                trackBackground: Color.white.opacity(0.18)
            )
        }
        return SaoWidgetPalette(
            background: .white,
            brand: green,
            danger: red,
            textPrimary: Color(red: 0.12, green: 0.12, blue: 0.14),
            textSecondary: Color(red: 0.42, green: 0.42, blue: 0.46),
            trackBackground: Color.black.opacity(0.12)
        )
    }

    static let green = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let orange = Color(red: 1.00, green: 0.62, blue: 0.04)
    static let red = Color(red: 1.00, green: 0.27, blue: 0.23)
    static let upload = Color(red: 0.66, green: 0.33, blue: 0.97)
    static let download = green

    static func ringColor(for value: Int, higherIsBetter: Bool = false) -> Color {
        if higherIsBetter {
            if value == 100 { return green }
            if value >= 80 { return orange }
            return red
        }
        if value < 70 { return green }
        if value < 90 { return orange }
        return red
    }
}

private struct RingGauge: View {
    @Environment(\.colorScheme) private var colorScheme
    let value: Int
    let label: String
    let diameter: CGFloat
    let higherIsBetter: Bool
    let available: Bool

    init(
        value: Int,
        label: String,
        diameter: CGFloat,
        higherIsBetter: Bool = false,
        available: Bool = true
    ) {
        self.value = value
        self.label = label
        self.diameter = diameter
        self.higherIsBetter = higherIsBetter
        self.available = available
    }

    var body: some View {
        let palette = SaoWidgetPalette.resolve(colorScheme)
        let value = available ? max(0, min(100, self.value)) : 0
        VStack(spacing: 2) {
            ZStack {
                Circle()
                    .stroke(
                        palette.trackBackground,
                        style: StrokeStyle(lineWidth: 3.5)
                    )
                if available {
                    Circle()
                        .trim(from: 0, to: CGFloat(value) / 100)
                        .stroke(
                            SaoWidgetPalette.ringColor(
                                for: value,
                                higherIsBetter: higherIsBetter
                            ),
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                }
                Text(available ? "\(value)%" : "--")
                    .font(.system(size: max(8, diameter * 0.22), weight: .semibold).monospacedDigit())
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(width: diameter, height: diameter)

            Text(label)
                .font(.system(size: 8.5, weight: .medium))
                .foregroundColor(palette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct LoadRings: View {
    @Environment(\.colorScheme) private var colorScheme
    let load1: Double
    let load5: Double
    let load15: Double
    let cores: Int
    let diameter: CGFloat
    let available: Bool

    var body: some View {
        let palette = SaoWidgetPalette.resolve(colorScheme)
        VStack(spacing: 2) {
            ZStack {
                ring(load1, inset: 0, palette: palette)
                ring(load5, inset: 4, palette: palette)
                ring(load15, inset: 8, palette: palette)
            }
            .frame(width: diameter, height: diameter)

            Text("负载")
                .font(.system(size: 8.5, weight: .medium))
                .foregroundColor(palette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func ring(
        _ load: Double,
        inset: CGFloat,
        palette: SaoWidgetPalette
    ) -> some View {
        let ratio = available
            ? min(max(load / Double(max(1, cores)), 0), 1)
            : 0
        let percent = Int((ratio * 100).rounded())
        return ZStack {
            Circle()
                .stroke(
                    palette.trackBackground,
                    style: StrokeStyle(lineWidth: 2.5)
                )
            if available {
                Circle()
                    .trim(from: 0, to: ratio)
                    .stroke(
                        SaoWidgetPalette.ringColor(for: percent),
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(inset)
    }
}

private struct NetCapsule: View {
    enum Direction: Equatable {
        case upload
        case download
    }

    let direction: Direction
    let speed: String
    let total: String

    private var color: Color {
        direction == .upload ? SaoWidgetPalette.upload : SaoWidgetPalette.download
    }

    private var symbol: String {
        direction == .upload ? "arrow.up.circle.fill" : "arrow.down.circle.fill"
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(color)
            Text(speed)
                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("·")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(color.opacity(0.75))
            Text(total)
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.12)))
        .frame(maxWidth: .infinity)
    }
}

struct LatencySample {
    let name: String
    let ms: Int
    let loss: Double

    init(name: String, ms: Int, loss: Double) {
        self.name = name
        self.ms = ms
        self.loss = loss
    }

    static func fromJSON(_ json: String?) -> [LatencySample] {
        guard let json, let data = json.data(using: .utf8),
              let value = try? JSONSerialization.jsonObject(with: data) else {
            return []
        }
        return fromValue(value)
    }

    static func fromValue(_ value: Any?) -> [LatencySample] {
        guard let values = value as? [[String: Any]] else { return [] }
        return values.compactMap { value in
            guard let name = value["name"] as? String,
                  let milliseconds = (value["ms"] as? NSNumber)?.intValue,
                  let loss = (value["loss"] as? NSNumber)?.doubleValue else {
                return nil
            }
            return LatencySample(name: name, ms: milliseconds, loss: loss)
        }
    }
}

private struct LatencyRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let samples: [LatencySample]

    var body: some View {
        let palette = SaoWidgetPalette.resolve(colorScheme)
        if samples.isEmpty {
            Text("暂无延迟数据")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(palette.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .top, spacing: 7) {
                ForEach(0..<min(samples.count, 3), id: \.self) { index in
                    cell(samples[index], palette: palette)
                }
            }
        }
    }

    private func cell(
        _ sample: LatencySample,
        palette: SaoWidgetPalette
    ) -> some View {
        let color = latencyColor(sample.ms, palette: palette)
        let fraction = sample.ms < 0
            ? 0
            : CGFloat(min(sample.ms, 300)) / 300
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                Text(sample.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 1)
                Text(sample.ms >= 0 ? "\(sample.ms)ms" : "--")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundColor(color)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.trackBackground)
                    Capsule()
                        .fill(color)
                        .frame(width: geometry.size.width * fraction)
                }
            }
            .frame(height: 4)
            if sample.loss >= 1 {
                Text("丢包 \(Int(sample.loss.rounded()))%")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(palette.danger)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func latencyColor(_ milliseconds: Int, palette: SaoWidgetPalette) -> Color {
        if milliseconds < 0 { return palette.textSecondary }
        if milliseconds < 100 { return SaoWidgetPalette.green }
        if milliseconds < 200 { return SaoWidgetPalette.orange }
        return SaoWidgetPalette.red
    }
}

private struct SaoStatusIcon: View {
    let symbol: String
    let fallbackSymbol: String
    let color: Color
    let size: CGFloat
    let accessibilityLabel: String

    var body: some View {
        Image(systemName: UIImage(systemName: symbol) == nil ? fallbackSymbol : symbol)
            .font(.system(size: size, weight: .semibold))
            .foregroundColor(color)
            .accessibilityLabel(accessibilityLabel)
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
    let onlineCountText: String
    let offlineCount: Int
    let totalCount: Int
    let onlineInt: Int
    let cpuInt: Int
    let ramInt: Int
    let swapInt: Int
    let diskInt: Int
    let upSpeed: String
    let downSpeed: String
    let upTotal: String
    let downTotal: String
    let time: String
    let expiry: String
    let ping: [LatencySample]

    static func loadFromDefaults(date: Date = Date()) -> ClusterOverviewEntry {
        let store = KomariWidgetStore()
        return ClusterOverviewEntry(
            date: date,
            title: store.string(forKey: "cluster_title") ?? "Komari Monitor",
            onlineCountText: store.string(forKey: "cluster_count_text") ?? "-- / --",
            offlineCount: store.integer(forKey: "cluster_offline_count") ?? 0,
            totalCount: store.integer(forKey: "cluster_total_count") ?? 0,
            onlineInt: store.integer(forKey: "cluster_online_int") ?? 0,
            cpuInt: store.integer(forKey: "cluster_cpu_int") ?? 0,
            ramInt: store.integer(forKey: "cluster_ram_int") ?? 0,
            swapInt: store.integer(forKey: "cluster_swap_int") ?? 0,
            diskInt: store.integer(forKey: "cluster_disk_int") ?? 0,
            upSpeed: store.string(forKey: "cluster_up_speed") ?? "--",
            downSpeed: store.string(forKey: "cluster_down_speed") ?? "--",
            upTotal: store.string(forKey: "cluster_up_total") ?? "--",
            downTotal: store.string(forKey: "cluster_down_total") ?? "--",
            time: store.string(forKey: "cluster_time") ?? "--:--",
            expiry: store.string(forKey: "cluster_expiry")
                ?? store.noDataMessage(fallback: "等待同步"),
            ping: LatencySample.fromJSON(
                store.string(forKey: "cluster_ping_json")
            )
        )
    }

    static let placeholder = ClusterOverviewEntry(
        date: Date(),
        title: "Komari Monitor",
        onlineCountText: "24 / 24",
        offlineCount: 0,
        totalCount: 24,
        onlineInt: 100,
        cpuInt: 14,
        ramInt: 50,
        swapInt: 0,
        diskInt: 35,
        upSpeed: "42 K/s",
        downSpeed: "21 K/s",
        upTotal: "773.96 GB",
        downTotal: "782.93 GB",
        time: "19:06",
        expiry: "状态健康",
        ping: [
            LatencySample(name: "东京", ms: 42, loss: 0),
            LatencySample(name: "洛杉矶", ms: 126, loss: 2),
            LatencySample(name: "新加坡", ms: 88, loss: 0),
        ]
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
        let statusColor = entry.totalCount == 0
            ? p.textSecondary
            : entry.offlineCount > 0
                ? SaoWidgetPalette.orange
                : SaoWidgetPalette.green

        GeometryReader { geometry in
            let reservedHeight: CGFloat = entry.expiry == "状态健康" ? 105 : 115
            let diameter = min(
                43,
                max(
                    24,
                    min(
                        (geometry.size.width - 36) / 5,
                        geometry.size.height - reservedHeight
                    )
                )
            )
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 5) {
                    Text(entry.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(p.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 2)
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 4) {
                            Text("\(entry.onlineCountText) 在线")
                                .font(.system(size: 9, weight: .semibold).monospacedDigit())
                                .foregroundColor(p.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            SaoStatusIcon(
                                symbol: entry.totalCount == 0
                                    ? "icloud.slash.fill"
                                    : entry.offlineCount > 0
                                        ? "exclamationmark.icloud.fill"
                                        : "checkmark.icloud.fill",
                                fallbackSymbol: entry.totalCount == 0
                                    ? "questionmark.circle.fill"
                                    : entry.offlineCount > 0
                                        ? "exclamationmark.circle.fill"
                                        : "checkmark.circle.fill",
                                color: statusColor,
                                size: 12,
                                accessibilityLabel: entry.totalCount == 0
                                    ? "暂无数据"
                                    : entry.offlineCount > 0
                                        ? "集群有离线节点"
                                        : "集群全部在线"
                            )
                            Text(entry.time)
                                .font(.system(size: 9, weight: .medium).monospacedDigit())
                                .foregroundColor(p.textSecondary)
                                .lineLimit(1)
                        }
                        if entry.expiry != "状态健康" {
                            Text(entry.expiry)
                                .font(.system(size: 8, weight: .medium))
                                .foregroundColor(p.danger)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                        }
                    }
                }
                Spacer(minLength: 2)

                HStack(spacing: 1) {
                    RingGauge(
                        value: entry.onlineInt,
                        label: "在线",
                        diameter: diameter,
                        higherIsBetter: true
                    )
                    RingGauge(value: entry.cpuInt, label: "CPU", diameter: diameter)
                    RingGauge(value: entry.ramInt, label: "内存", diameter: diameter)
                    RingGauge(value: entry.swapInt, label: "Swap", diameter: diameter)
                    RingGauge(value: entry.diskInt, label: "磁盘", diameter: diameter)
                }
                .frame(height: diameter + 13)
                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    NetCapsule(
                        direction: .upload,
                        speed: entry.upSpeed,
                        total: entry.upTotal
                    )
                    NetCapsule(
                        direction: .download,
                        speed: entry.downSpeed,
                        total: entry.downTotal
                    )
                }
                Spacer(minLength: 2)
                LatencyRow(samples: entry.ping)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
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
    let online: Bool
    let cpuInt: Int
    let ramInt: Int
    let swapInt: Int
    let diskInt: Int
    let load1: Double
    let load5: Double
    let load15: Double
    let cores: Int
    let upSpeed: String
    let downSpeed: String
    let upTotal: String
    let downTotal: String
    let uptimeDays: Int
    let speed: String
    let updated: String
    let ping: [LatencySample]
    let pingAverageMs: Int
    let pingAverageLoss: Double

    static func loadFromDefaults(date: Date = Date()) -> NodeStatusEntry {
        let store = KomariWidgetStore()
        return NodeStatusEntry(
            date: date,
            uuid: store.string(forKey: "node_uuid") ?? "",
            name: store.string(forKey: "node_name") ?? "未绑定节点",
            online: store.bool(forKey: "node_online") ?? false,
            cpuInt: store.integer(forKey: "node_cpu_int") ?? 0,
            ramInt: store.integer(forKey: "node_ram_int") ?? 0,
            swapInt: store.integer(forKey: "node_swap_int") ?? 0,
            diskInt: store.integer(forKey: "node_disk_int") ?? 0,
            load1: store.double(forKey: "node_load1") ?? 0,
            load5: store.double(forKey: "node_load5") ?? 0,
            load15: store.double(forKey: "node_load15") ?? 0,
            cores: store.integer(forKey: "node_cores") ?? 1,
            upSpeed: store.string(forKey: "node_up_speed") ?? "--",
            downSpeed: store.string(forKey: "node_down_speed") ?? "--",
            upTotal: store.string(forKey: "node_up_total") ?? "--",
            downTotal: store.string(forKey: "node_down_total") ?? "--",
            uptimeDays: store.integer(forKey: "node_uptime_days") ?? 0,
            speed: store.string(forKey: "node_speed")
                ?? store.noDataMessage(
                    fallback: store.hasGroupContainer ? "打开 APP 同步" : "App Group 不可用"
                ),
            updated: store.string(forKey: "node_updated") ?? "--:--",
            ping: LatencySample.fromJSON(
                store.string(forKey: "node_ping_json")
            ),
            pingAverageMs: store.integer(forKey: "node_ping_avg_ms") ?? -1,
            pingAverageLoss: store.double(forKey: "node_ping_avg_loss") ?? 0
        )
    }

    static let placeholder = NodeStatusEntry(
        date: Date(),
        uuid: "",
        name: "🇯🇵 Tokyo-01",
        online: true,
        cpuInt: 14,
        ramInt: 50,
        swapInt: 0,
        diskInt: 35,
        load1: 0.8,
        load5: 0.6,
        load15: 0.5,
        cores: 4,
        upSpeed: "42 K/s",
        downSpeed: "21 K/s",
        upTotal: "773.96 GB",
        downTotal: "782.93 GB",
        uptimeDays: 128,
        speed: "--",
        updated: "19:06",
        ping: [
            LatencySample(name: "东京", ms: 42, loss: 0),
            LatencySample(name: "洛杉矶", ms: 126, loss: 2),
            LatencySample(name: "新加坡", ms: 88, loss: 0),
        ],
        pingAverageMs: 85,
        pingAverageLoss: 0.7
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
                online: node["online"] as? Bool ?? false,
                cpuInt: node["cpu_int"] as? Int ?? 0,
                ramInt: node["ram_int"] as? Int ?? 0,
                swapInt: node["swap_int"] as? Int ?? 0,
                diskInt: node["disk_int"] as? Int ?? 0,
                load1: (node["load1"] as? NSNumber)?.doubleValue ?? 0,
                load5: (node["load5"] as? NSNumber)?.doubleValue ?? 0,
                load15: (node["load15"] as? NSNumber)?.doubleValue ?? 0,
                cores: node["cores"] as? Int ?? 1,
                upSpeed: node["up_speed"] as? String ?? "--",
                downSpeed: node["down_speed"] as? String ?? "--",
                upTotal: node["up_total"] as? String ?? "--",
                downTotal: node["down_total"] as? String ?? "--",
                uptimeDays: node["uptime_days"] as? Int ?? 0,
                speed: node["speed"] as? String ?? "节点当前离线",
                updated: store.string(forKey: "node_updated") ?? "--:--",
                ping: LatencySample.fromValue(node["ping"]),
                pingAverageMs: (node["ping_avg_ms"] as? NSNumber)?.intValue ?? -1,
                pingAverageLoss: (node["ping_avg_loss"] as? NSNumber)?.doubleValue ?? 0
            )
        }

        return NodeStatusEntry(
            date: date,
            uuid: "",
            name: configuration.node?.displayString ?? "未找到",
            online: false,
            cpuInt: 0,
            ramInt: 0,
            swapInt: 0,
            diskInt: 0,
            load1: 0,
            load5: 0,
            load15: 0,
            cores: 1,
            upSpeed: "--",
            downSpeed: "--",
            upTotal: "--",
            downTotal: "--",
            uptimeDays: 0,
            speed: "节点不在当前站点",
            updated: store.string(forKey: "node_updated") ?? "--:--",
            ping: [],
            pingAverageMs: -1,
            pingAverageLoss: 0
        )
    }
}

struct NodeStatusWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetFamily) private var family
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
        GeometryReader { geometry in
            Group {
                if family == .systemSmall {
                    smallLayout(
                        palette: p,
                        width: geometry.size.width,
                        height: geometry.size.height
                    )
                } else {
                    mediumLayout(
                        palette: p,
                        width: geometry.size.width,
                        height: geometry.size.height
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .komariWidgetBackground(p.background)
        .widgetURL(deepLinkURL)
    }

    private func smallLayout(
        palette: SaoWidgetPalette,
        width: CGFloat,
        height: CGFloat
    ) -> some View {
        let diameter = min(40, max(24, min((width - 28) / 3, height - 105)))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text(entry.name)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 3)
                statusIcon(palette: palette, size: 14)
            }
            Spacer(minLength: 3)

            HStack(spacing: 1) {
                RingGauge(
                    value: entry.cpuInt,
                    label: "CPU",
                    diameter: diameter,
                    available: entry.online
                )
                RingGauge(
                    value: entry.ramInt,
                    label: "内存",
                    diameter: diameter,
                    available: entry.online
                )
                RingGauge(
                    value: entry.diskInt,
                    label: "磁盘",
                    diameter: diameter,
                    available: entry.online
                )
            }
            .frame(height: diameter + 13)
            Spacer(minLength: 3)

            if entry.online {
                VStack(alignment: .leading, spacing: 2) {
                    Text("↑ \(entry.upSpeed)")
                        .foregroundColor(SaoWidgetPalette.upload)
                    Text("↓ \(entry.downSpeed)")
                        .foregroundColor(SaoWidgetPalette.download)
                }
                .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            } else {
                Text(entry.speed)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 2)
            smallLatencyLine(palette: palette)
        }
        .padding(9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func mediumLayout(
        palette: SaoWidgetPalette,
        width: CGFloat,
        height: CGFloat
    ) -> some View {
        let diameter = min(44, max(24, min((width - 36) / 5, height - 105)))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Text(entry.name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 2)
                HStack(spacing: 5) {
                    Text("\(entry.uptimeDays) 天")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundColor(palette.textSecondary)
                        .lineLimit(1)
                    statusIcon(palette: palette, size: 14)
                    Text(entry.updated)
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundColor(palette.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 2)

            HStack(spacing: 1) {
                LoadRings(
                    load1: entry.load1,
                    load5: entry.load5,
                    load15: entry.load15,
                    cores: entry.cores,
                    diameter: diameter,
                    available: entry.online
                )
                RingGauge(
                    value: entry.cpuInt,
                    label: "CPU",
                    diameter: diameter,
                    available: entry.online
                )
                RingGauge(
                    value: entry.ramInt,
                    label: "内存",
                    diameter: diameter,
                    available: entry.online
                )
                RingGauge(
                    value: entry.swapInt,
                    label: "Swap",
                    diameter: diameter,
                    available: entry.online
                )
                RingGauge(
                    value: entry.diskInt,
                    label: "磁盘",
                    diameter: diameter,
                    available: entry.online
                )
            }
            .frame(height: diameter + 13)
            Spacer(minLength: 2)

            if entry.online {
                HStack(spacing: 6) {
                    NetCapsule(
                        direction: .upload,
                        speed: entry.upSpeed,
                        total: entry.upTotal
                    )
                    NetCapsule(
                        direction: .download,
                        speed: entry.downSpeed,
                        total: entry.downTotal
                    )
                }
            } else {
                Text(entry.speed)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 2)
            LatencyRow(samples: entry.ping)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func statusIcon(palette: SaoWidgetPalette, size: CGFloat) -> some View {
        SaoStatusIcon(
            symbol: entry.online ? "checkmark.icloud.fill" : "xmark.icloud.fill",
            fallbackSymbol: entry.online ? "checkmark.circle.fill" : "xmark.circle.fill",
            color: entry.online ? SaoWidgetPalette.green : palette.danger,
            size: size,
            accessibilityLabel: entry.online ? "在线" : "离线"
        )
    }

    @ViewBuilder
    private func smallLatencyLine(palette: SaoWidgetPalette) -> some View {
        if entry.pingAverageMs > 0 {
            let loss = Int(entry.pingAverageLoss.rounded())
            Text("延迟 \(entry.pingAverageMs)ms · 丢包 \(loss)%")
                .font(.system(size: 8.5, weight: .medium).monospacedDigit())
                .foregroundColor(latencyColor(entry.pingAverageMs, palette: palette))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else if entry.pingAverageLoss >= 1 {
            let loss = Int(entry.pingAverageLoss.rounded())
            Text("延迟 -- · 丢包 \(loss)%")
                .font(.system(size: 8.5, weight: .medium).monospacedDigit())
                .foregroundColor(palette.danger)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else {
            Text("延迟 --")
                .font(.system(size: 8.5, weight: .medium))
                .foregroundColor(palette.textSecondary)
                .lineLimit(1)
        }
    }

    private func latencyColor(_ milliseconds: Int, palette: SaoWidgetPalette) -> Color {
        if milliseconds < 0 { return palette.textSecondary }
        if milliseconds < 100 { return SaoWidgetPalette.green }
        if milliseconds < 200 { return SaoWidgetPalette.orange }
        return SaoWidgetPalette.red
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

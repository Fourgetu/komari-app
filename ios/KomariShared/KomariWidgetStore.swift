import Foundation

let kKomariAppGroupId = "group.com.komari.komariApp"

struct KomariWidgetStore {
    let hasGroupContainer: Bool
    let containerPath: String?
    let readStatus: String
    let defaultsStatus: String?
    private let containerURL: URL?
    private let snapshotFileExists: Bool
    private let snapshot: [String: Any]
    private let defaults: UserDefaults?

    init() {
        let containerURL = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: kKomariAppGroupId)
        self.containerURL = containerURL
        hasGroupContainer = containerURL != nil
        containerPath = containerURL?.path
        let defaults = UserDefaults(suiteName: kKomariAppGroupId)
        self.defaults = defaults
        if defaults == nil {
            defaultsStatus = nil
        } else if let writtenAt = defaults?.string(forKey: "snapshot_written_at"),
                  !writtenAt.isEmpty {
            defaultsStatus = "has_data"
        } else {
            defaultsStatus = "empty"
        }

        guard let containerURL else {
            snapshotFileExists = false
            readStatus = "no_container"
            snapshot = [:]
            return
        }

        let snapshotURL = containerURL.appendingPathComponent("komari_widget.json")
        let fileExists = FileManager.default.fileExists(atPath: snapshotURL.path)
        snapshotFileExists = fileExists
        guard fileExists else {
            readStatus = "missing"
            snapshot = [:]
            return
        }

        let data: Data
        do {
            data = try Data(contentsOf: snapshotURL)
        } catch {
            let nsError = error as NSError
            readStatus = "read_error:\(nsError.domain):\(nsError.code)"
            snapshot = [:]
            return
        }

        let loadedSnapshot: [String: Any]
        do {
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                readStatus = "parse_error"
                snapshot = [:]
                return
            }
            loadedSnapshot = json
        } catch {
            readStatus = "parse_error"
            snapshot = [:]
            return
        }

        readStatus = "ok"
        let defaultsWrittenAt = defaults?.string(forKey: "snapshot_written_at") ?? ""
        let snapshotWrittenAt = loadedSnapshot["snapshot_written_at"] as? String ?? ""
        snapshot = defaultsWrittenAt > snapshotWrittenAt ? [:] : loadedSnapshot
    }

    func string(forKey key: String) -> String? {
        (snapshot[key] as? String) ?? defaults?.string(forKey: key)
    }

    func integer(forKey key: String) -> Int? {
        (snapshot[key] as? Int) ?? defaults?.integer(forKey: key)
    }

    func double(forKey key: String) -> Double? {
        if let value = snapshot[key] as? NSNumber {
            return value.doubleValue
        }
        if let value = defaults?.object(forKey: key) as? NSNumber {
            return value.doubleValue
        }
        return nil
    }

    func bool(forKey key: String) -> Bool? {
        (snapshot[key] as? Bool) ?? defaults?.bool(forKey: key)
    }

    func nodes() -> [[String: Any]] {
        guard let json = string(forKey: "nodes_json"),
              let data = json.data(using: .utf8),
              let nodes = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return nodes
    }

    func noDataMessage(fallback: String) -> String {
        switch readStatus {
        case "no_container":
            return "App Group 不可用"
        case "missing":
            return "未找到共享文件"
        case "parse_error":
            return "数据解析失败"
        default:
            guard readStatus.hasPrefix("read_error:") else {
                return fallback
            }
            let code = readStatus.split(separator: ":").last.map(String.init) ?? "?"
            return "读取被拒 (\(code))"
        }
    }

    func writeProbe(source: String, configuredUUID: String? = nil) {
        guard let containerURL else { return }
        let path: Any = containerPath.map { $0 as Any } ?? NSNull()
        let defaultsState: Any = defaultsStatus.map { $0 as Any } ?? NSNull()
        let configuredNode: Any = configuredUUID.map { $0 as Any } ?? NSNull()
        let probe: [String: Any] = [
            "source": source,
            "at": ISO8601DateFormatter().string(from: Date()),
            "container_path": path,
            "file_exists": snapshotFileExists,
            "read_status": readStatus,
            "defaults_status": defaultsState,
            "nodes_count": nodes().count,
            "configured_uuid": configuredNode,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: probe) else {
            return
        }
        try? data.write(
            to: containerURL.appendingPathComponent("widget_probe_\(source).json"),
            options: .atomic
        )
    }
}

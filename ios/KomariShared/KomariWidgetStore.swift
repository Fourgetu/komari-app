import Foundation

let kKomariAppGroupId = "group.com.komari.komariApp"

struct KomariWidgetStore {
    let hasGroupContainer: Bool
    private let snapshot: [String: Any]
    private let defaults: UserDefaults?

    init() {
        let containerURL = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: kKomariAppGroupId)
        hasGroupContainer = containerURL != nil
        let defaults = UserDefaults(suiteName: kKomariAppGroupId)
        let loadedSnapshot: [String: Any]
        if let snapshotURL = containerURL?.appendingPathComponent("komari_widget.json"),
           let data = try? Data(contentsOf: snapshotURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            loadedSnapshot = json
        } else {
            loadedSnapshot = [:]
        }
        let defaultsWrittenAt = defaults?.string(forKey: "snapshot_written_at") ?? ""
        let snapshotWrittenAt = loadedSnapshot["snapshot_written_at"] as? String ?? ""
        snapshot = defaultsWrittenAt > snapshotWrittenAt ? [:] : loadedSnapshot
        self.defaults = defaults
    }

    func string(forKey key: String) -> String? {
        (snapshot[key] as? String) ?? defaults?.string(forKey: key)
    }

    func integer(forKey key: String) -> Int? {
        (snapshot[key] as? Int) ?? defaults?.integer(forKey: key)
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
}

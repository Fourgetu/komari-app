import Intents

final class IntentHandler: INExtension, SelectNodeIntentHandling {
    override func handler(for intent: INIntent) -> Any {
        self
    }

    func provideNodeOptionsCollection(
        for intent: SelectNodeIntent,
        with completion: @escaping (INObjectCollection<NodeOption>?, Error?) -> Void
    ) {
        let store = KomariWidgetStore()
        store.writeProbe(source: "intents")
        let options = store.nodes().compactMap { node -> NodeOption? in
            guard let uuid = node["uuid"] as? String,
                  let name = node["name"] as? String else {
                return nil
            }
            return NodeOption(identifier: uuid, display: name)
        }
        completion(INObjectCollection(items: options), nil)
    }
}

import Foundation
import Sharing

struct WatchedAppsKey: SharedKey {
    typealias Value = [WatchedApp]
    private let file: FileStorageKey<Value>

    init(_ url: URL = .documentsDirectory.appending(component: "watched-apps.json")) {
        file = .fileStorage(url)
    }

    var id: FileStorageKeyID { file.id }

    func load(context: LoadContext<Value>, continuation: LoadContinuation<Value>) {
        file.load(context: context, continuation: continuation)
    }

    func subscribe(context: LoadContext<Value>, subscriber: SharedSubscriber<Value>) -> SharedSubscription {
        file.subscribe(context: context, subscriber: subscriber)
    }

    func save(_ value: Value, context: SaveContext, continuation: SaveContinuation) {
        // A second edit within a second would otherwise be deferred and lost on
        // exit. These small, infrequent edits can change whether the Mac sleeps.
        file.save(value, context: .userInitiated, continuation: continuation)
    }
}

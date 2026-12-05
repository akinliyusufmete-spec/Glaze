import Foundation

/// One `CanvasStore` per Space (desktop). With "separate drawings per Space" off, everything
/// uses the single `sharedKey` store, exactly as before.
@MainActor
final class CanvasStoreRegistry {
    static let sharedKey: UInt64 = 0

    private var stores: [UInt64: CanvasStore] = [:]
    private(set) var activeKey: UInt64 = CanvasStoreRegistry.sharedKey

    var activeStore: CanvasStore { store(for: activeKey) }
    var storeCount: Int { stores.count }

    /// The store for `key`, created empty the first time it's asked for.
    func store(for key: UInt64) -> CanvasStore {
        if let existing = stores[key] { return existing }
        let created = CanvasStore()
        stores[key] = created
        return created
    }

    /// Makes `key` the active Space and returns its store.
    @discardableResult
    func activate(key: UInt64) -> CanvasStore {
        activeKey = key
        return store(for: key)
    }
}

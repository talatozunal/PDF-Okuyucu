import Foundation

final class CloudSyncService {
    static let shared = CloudSyncService()

    private let store = NSUbiquitousKeyValueStore.default
    private let localStore = UserDefaults.standard
    private let lastPagesKey = "pdfReader.lastPages"
    private let nightModeKey = "pdfReader.nightMode"

    private init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(externalDidChange),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: store
        )
        store.synchronize()
    }

    @objc private func externalDidChange(_ notification: Notification) {
        store.synchronize()
        NotificationCenter.default.post(name: .cloudSyncDidChange, object: nil)
    }

    func lastPage(for documentName: String) -> Int? {
        // 1. Önce cihazdaki yerel kayıt (en güncel)
        let localKey = "pdfReader.lastPage.\(documentName)"
        if localStore.object(forKey: localKey) != nil {
            return localStore.integer(forKey: localKey)
        }
        // 2. Yoksa iCloud senkron kaydından dene (yeni cihaz senaryosu)
        guard let dictionary = store.dictionary(forKey: lastPagesKey) as? [String: Int] else { return nil }
        return dictionary[documentName]
    }

    func setLastPage(_ page: Int, for documentName: String) {
        // Her iki yere de yaz: yerel (her zaman çalışır) + iCloud (cihazlar arası)
        localStore.set(page, forKey: "pdfReader.lastPage.\(documentName)")
        var dictionary = store.dictionary(forKey: lastPagesKey) as? [String: Int] ?? [:]
        dictionary[documentName] = page
        store.set(dictionary, forKey: lastPagesKey)
        store.synchronize()
    }

    private let readingModeKey = "pdfReader.readingMode"

    func readingMode() -> String? {
        store.string(forKey: readingModeKey)
    }

    func setReadingMode(_ value: String) {
        store.set(value, forKey: readingModeKey)
        store.synchronize()
    }

    func nightMode() -> Bool? {
        if store.object(forKey: nightModeKey) == nil { return nil }
        return store.bool(forKey: nightModeKey)
    }

    func setNightMode(_ value: Bool) {
        store.set(value, forKey: nightModeKey)
        store.synchronize()
    }
}

extension Notification.Name {
    static let cloudSyncDidChange = Notification.Name("CloudSyncService.didChange")
}

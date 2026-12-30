import Foundation

final class BookmarkStore {
    static let shared = BookmarkStore()

    private let storageKey = "pdfReader.bookmarks"

    private init() {}

    private func loadAll() -> [String: [Int]] {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return [:] }
        return (try? JSONDecoder().decode([String: [Int]].self, from: data)) ?? [:]
    }

    private func saveAll(_ dictionary: [String: [Int]]) {
        if let data = try? JSONEncoder().encode(dictionary) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    func bookmarks(for documentName: String) -> [Int] {
        loadAll()[documentName]?.sorted() ?? []
    }

    func isBookmarked(page: Int, documentName: String) -> Bool {
        loadAll()[documentName]?.contains(page) ?? false
    }

    func toggle(page: Int, documentName: String) {
        var all = loadAll()
        var pages = all[documentName] ?? []
        if let index = pages.firstIndex(of: page) {
            pages.remove(at: index)
        } else {
            pages.append(page)
        }
        all[documentName] = pages
        saveAll(all)
    }

    func clear(documentName: String) {
        var all = loadAll()
        all.removeValue(forKey: documentName)
        saveAll(all)
    }
}

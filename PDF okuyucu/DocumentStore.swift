import Combine
import Foundation
import UniformTypeIdentifiers

final class DocumentStore: ObservableObject {
    @Published var recents: [RecentDocument] = []
    // Kullanıcının oluşturduğu klasörler (sırası korunur, sınırsız sayıda)
    @Published var customFolders: [String] = []

    private let storageKey = "pdfReader.recentDocuments"
    private let foldersKey = "pdfReader.customFolders"
    private let seededDemosKey = "pdfReader.seededBundledDemos"

    init() {
        load()
        if let folders = UserDefaults.standard.array(forKey: foldersKey) as? [String] {
            customFolders = folders
        }
        // Geçiş: "Genel" klasörü kaldırıldı → belgeler klasörsüz hale gelir
        if recents.contains(where: { $0.folder == "Genel" }) {
            for i in recents.indices where recents[i].folder == "Genel" {
                recents[i].folder = nil
            }
            save()
        }
        seedBundledDemos()
    }

    // Uygulama paketine eklenen demo PDF'ler "Son Belgeler" listesine otomatik
    // girmez. İlk açılışta bunları uygulamanın Documents klasörüne kopyalayıp
    // kütüphaneye kaydederiz; kullanıcı silerse bir daha geri gelmez.
    private func seedBundledDemos() {
        var seeded = Set(UserDefaults.standard.array(forKey: seededDemosKey) as? [String] ?? [])
        var added = false

        for (name, sourceURL) in bundledPDFs() {
            guard !seeded.contains(name) else { continue }

            let destinationURL = appDocumentsDirectory.appendingPathComponent(name)
            do {
                if FileManager.default.fileExists(atPath: destinationURL.path) {
                    let srcSize = try sourceURL.resourceValues(forKeys: [.fileSizeKey]).fileSize
                    let dstSize = try destinationURL.resourceValues(forKeys: [.fileSizeKey]).fileSize
                    // Önceki testlerden kalan boş/eksik kopya varsa güncel sürümle değiştir
                    if srcSize != dstSize {
                        try FileManager.default.removeItem(at: destinationURL)
                        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
                    }
                } else {
                    try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
                }
            } catch {
                print("Demo PDF kopyalanamadı (\(name)): \(error.localizedDescription)")
                continue
            }

            let existing = recents.first(where: { $0.name == name })
            recents.removeAll { $0.name == name }
            recents.insert(
                RecentDocument(
                    name: name,
                    bookmarkData: Data(),
                    lastOpened: existing?.lastOpened ?? Date(),
                    folder: existing?.folder,
                    lastPage: existing?.lastPage
                ),
                at: 0
            )
            seeded.insert(name)
            added = true
        }

        if added {
            save()
            UserDefaults.standard.set(Array(seeded), forKey: seededDemosKey)
        }
    }

    /// Paket kökü ve .lproj klasörlerindeki PDF'leri bulur (aynı adı tekrarlamaz).
    private func bundledPDFs() -> [(name: String, url: URL)] {
        let root = Bundle.main.bundleURL
        let fm = FileManager.default
        var directories = [root]
        if let contents = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            directories += contents.filter { $0.pathExtension.lowercased() == "lproj" }
        }

        var found: [String: URL] = [:]
        for directory in directories {
            guard let files = try? fm.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }
            for file in files where file.pathExtension.lowercased() == "pdf" {
                // Kök klasördeki dosya .lproj içindeki kopyaya tercih edilir
                if found[file.lastPathComponent] == nil || directory == root {
                    found[file.lastPathComponent] = file
                }
            }
        }
        return found.map { (name: $0.key, url: $0.value) }.sorted { $0.name < $1.name }
    }

    // Uygulamanın kendi güvenli Documents klasörü
    private var appDocumentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        do {
            recents = try JSONDecoder().decode([RecentDocument].self, from: data)
        } catch {
            recents = []
        }
    }

    func save() {
        do {
            let data = try JSONEncoder().encode(recents)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            // Hata yoksayıldı
        }
    }

    func add(url: URL) -> URL? {
        let canAccess = url.startAccessingSecurityScopedResource()
        defer {
            if canAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let fileName = url.lastPathComponent
        let destinationURL = appDocumentsDirectory.appendingPathComponent(fileName)

        // Aynı dosya zaten uygulama klasöründeyse kopyalama yapma
        // (kendini sil-kopyala hatasını önler)
        let isSameFile = destinationURL.standardizedFileURL == url.standardizedFileURL
        if !isSameFile {
            do {
                // Eğer aynı isimde dosya zaten varsa önce eskisini sil (kilitlenmeyi önler)
                if FileManager.default.fileExists(atPath: destinationURL.path) {
                    try FileManager.default.removeItem(at: destinationURL)
                }
                // Yeni dosyayı uygulamanın güvenli klasörüne kopyala
                try FileManager.default.copyItem(at: url, to: destinationURL)
            } catch {
                print("Dosya kopyalama hatası: \(error.localizedDescription)")
                return nil
            }
        }

        let existing = recents.first(where: { $0.name == fileName })
        recents.removeAll { $0.name == fileName }

        let document = RecentDocument(
            name: fileName,
            bookmarkData: Data(),
            lastOpened: Date(),
            folder: existing?.folder, // "Genel" klasörü kaldırıldı → yeni belge klasörsüz
            lastPage: existing?.lastPage
        )
        recents.insert(document, at: 0)

        if recents.count > 25 {
            recents = Array(recents.prefix(25))
        }
        save()
        
        return destinationURL
    }

    // Okuma konumu (kaldığınız sayfa) — listede görünür ve yeniden açınca devam eder
    func updateLastPage(_ page: Int, forName name: String) {
        guard let index = recents.firstIndex(where: { $0.name == name }) else { return }
        guard recents[index].lastPage != page else { return }
        recents[index].lastPage = page
        save()
    }

    func lastPage(forName name: String) -> Int? {
        recents.first(where: { $0.name == name })?.lastPage
    }

    func resolve(_ document: RecentDocument) -> URL? {
        let localURL = appDocumentsDirectory.appendingPathComponent(document.name)
        if FileManager.default.fileExists(atPath: localURL.path) {
            return localURL
        }
        return nil
    }

    func remove(_ document: RecentDocument) {
        let localURL = appDocumentsDirectory.appendingPathComponent(document.name)
        try? FileManager.default.removeItem(at: localURL)
        
        recents.removeAll { $0.id == document.id }
        save()
    }

    func clear() {
        for doc in recents {
            let localURL = appDocumentsDirectory.appendingPathComponent(doc.name)
            try? FileManager.default.removeItem(at: localURL)
        }
        recents.removeAll()
        save()
    }

    func move(_ document: RecentDocument, toFolder folder: String) {
        if let index = recents.firstIndex(where: { $0.id == document.id }) {
            recents[index].folder = folder
            save()
        }
    }

    /// Belgeyi klasörsüz yapar (yalnızca "Tümü" listesinde görünür)
    func moveOutOfFolder(_ document: RecentDocument) {
        if let index = recents.firstIndex(where: { $0.id == document.id }), recents[index].folder != nil {
            recents[index].folder = nil
            save()
        }
    }

    // MARK: - Klasör Yönetimi (sınırsız sayıda ve isim)

    /// Belgelerin kullan tüm klasörleri (kullanıcı klasörleri + belgelerin bulunduğu klasörler)
    var allFolderNames: Set<String> {
        var names = Set(customFolders)
        for doc in recents {
            if let folder = doc.folder {
                names.insert(folder)
            }
        }
        return names
    }

    func folderDocumentCount(_ folder: String) -> Int {
        recents.filter { $0.folder == folder }.count
    }

    /// Yeni klasör oluşturur. Aynı isimde klasör varsa false döner.
    @discardableResult
    func addFolder(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "Tümü", !allFolderNames.contains(trimmed) else {
            return false
        }
        customFolders.append(trimmed)
        saveFolders()
        return true
    }

    /// Klasörü yeniden adlandırır; içindeki belgeler de taşınır.
    @discardableResult
    func renameFolder(from old: String, to newName: String) -> Bool {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != old, trimmed != "Tümü",
              !allFolderNames.contains(trimmed) else { return false }

        if let index = customFolders.firstIndex(of: old) {
            customFolders[index] = trimmed
            saveFolders()
        }
        for i in recents.indices where recents[i].folder == old {
            recents[i].folder = trimmed
        }
        save()
        return true
    }

    /// Boş klasörü siler (içinde belge varsa false döner).
    @discardableResult
    func removeFolder(_ folder: String) -> Bool {
        guard folderDocumentCount(folder) == 0 else { return false }
        customFolders.removeAll { $0 == folder }
        saveFolders()
        return true
    }

    private func saveFolders() {
        UserDefaults.standard.set(customFolders, forKey: foldersKey)
    }
}


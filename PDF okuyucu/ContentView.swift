import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import UIKit

struct ContentView: View {
    @EnvironmentObject private var store: DocumentStore
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .turkish
    @ObservedObject private var chapterLibrary = ChapterLibrary.shared
    
    private var isEn: Bool { appLanguage == .english }
    // Özel Turkuaz Renk Paleti
    private let turquoisePrimary = Color(red: 0.05, green: 0.62, blue: 0.68)
    private let turquoiseBright = Color(red: 0.12, green: 0.78, blue: 0.80)
    private let turquoiseDark = Color(red: 0.02, green: 0.42, blue: 0.48)
    
    private var folderOptions: [String] {
        // İlk sırada hep "Tümü" kalır, sonra kullanıcının kendi klasörleri gelir
        var result = ["Tümü"]
        result.append(contentsOf: store.customFolders)
        // Belgelerin bulunduğu ama listede olmayan klasörler
        for folder in store.recents.compactMap({ $0.folder })
        where !result.contains(folder) {
            result.append(folder)
        }
        return result
    }
    
    private var filteredRecents: [RecentDocument] {
        if selectedFolder == "Tümü" { return store.recents }
        return store.recents.filter { $0.folder == selectedFolder }
    }
    
    @State private var showPicker = false
    @State private var selectedURL: URL?
    @State private var errorMessage: String?
    @State private var selectedFolder = "Tümü"
    // Klasör adı girişi (oluştur / yeniden adlandır) — iOS 16.1'de uyarı içindeki
    // TextField klavye açmadığı için sheet kullanılıyor
    @State private var folderNameSheet: FolderNameRequest?
    @State private var moveDoc: RecentDocument?
    // Silme akışı: "Tümü"nde kalıcı silme onayı, klasörlerde iki seçenekli silme
    @State private var deleteDocConfirm: RecentDocument?
    @State private var folderDeleteDoc: RecentDocument?
    // Dolu klasör silme onayı (belgeler "Tümü"ne taşınır)
    @State private var deleteFolderTarget: String?
    @State private var showAbout = false
    // Listeden okuma aksiyonları ile açılırken okuyucuya geçirilen komutlar
    @State private var pendingInitialPage: Int? = nil
    @State private var pendingAutoRead = false
    @State private var chaptersSheetDoc: RecentDocument?

    
    
    
    var body: some View {
        ZStack {
            // Sabit Turkuaz Arka Plan (Layout döngüsü yaratmaz)
            LinearGradient(
                colors: [turquoiseDark, turquoisePrimary, turquoiseBright],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Ana Dış Çerçeve
            VStack(spacing: 0) {
                // Üst Başlık Çubuğu
             
                // Üst Başlık Çubuğu
                HStack {
                    // SOL TARAF: Bilgi (Info) ve Temizle Butonları
                    HStack(spacing: 8) {
                        Button {
                            showAbout = true
                        } label: {
                            Image(systemName: "info.circle.fill")
                                .font(.title3)
                                .foregroundColor(.white)
                        }
                        .accessibilityLabel(isEn ? "About & Help" : "Hakkında ve Yardım")

                        if !store.recents.isEmpty {
                            Button {
                                store.clear()
                            } label: {
                                Text(isEn ? "Clear" : "Temizle")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.white.opacity(0.22))
                                    .foregroundColor(.white)
                                    .clipShape(Capsule())
                            }
                        }
                    }

                    Spacer()

                    // ORTA: Uygulama Başlığı
                    HStack(spacing: 6) {
                        Image(systemName: "doc.richtext.fill")
                        Text(isEn ? "PDF Reader" : "PDF Okuyucu Duo")
                    }
                    .font(.headline.weight(.bold))
                    .foregroundColor(.white)

                    Spacer()

                    // SAĞ TARAF: TR/EN Dil Seçici ve PDF Ekle (+) Butonu
                    HStack(spacing: 8) {
                        Button {
                            appLanguage = (appLanguage == .turkish) ? .english : .turkish
                            UserDefaults.standard.removeObject(forKey: "preferredVoiceIdentifier")
                        } label: {
                            Text(isEn ? "EN" : "TR")
                                .font(.caption.weight(.bold))
                                .foregroundColor(turquoiseDark)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.9))
                                .clipShape(Capsule())
                        }

                        Button {
                            showPicker = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(turquoiseDark)
                                .padding(8)
                                .background(Color.white)
                                .clipShape(Circle())
                        }
                        .accessibilityLabel(isEn ? "Open PDF" : "PDF Aç")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(turquoiseDark)

                // İçerik Alanı

                // İçerik Alanı
                if store.recents.isEmpty {
                    emptyState
                } else {
                    documentListView
                }
            }

            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(12)
        }
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first, let localURL = store.add(url: url) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        pendingInitialPage = nil
                        pendingAutoRead = false
                        selectedURL = localURL
                    }
                } else {
                    errorMessage = "PDF dosyası uygulamaya aktarılamadı."
                }
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
        .fullScreenCover(item: $selectedURL) { url in
            ReaderView(
                url: url,
                onClose: {
                    pendingInitialPage = nil
                    pendingAutoRead = false
                    selectedURL = nil
                },
                initialPage: pendingInitialPage,
                autoRead: pendingAutoRead
            )
            .environmentObject(store)
        }
        // Belgeyi başka klasöre taşıma ("Klasöre Taşı")
        .sheet(item: $moveDoc) { document in
            MoveToFolderSheet(
                document: document,
                currentFolder: document.folder,
                folderNames: folderOptions.filter { $0 != "Tümü" },
                onMove: { folder in
                    moveDoc = nil
                    if let folder {
                        store.move(document, toFolder: folder)
                    } else {
                        store.moveOutOfFolder(document)
                    }
                }
            )
        }
        // Kitap listesindeki "Bölümleri Aç & Oku" → bölüm listesi
        .sheet(item: $chaptersSheetDoc) { document in
            ChapterSheet(
                document: document,
                onSelectPage: { pageIndex in
                    chaptersSheetDoc = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        openReader(document, page: pageIndex, autoRead: false)
                    }
                },
                onListenPage: { pageIndex in
                    chaptersSheetDoc = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        openReader(document, page: pageIndex, autoRead: true)
                    }
                }
            )
        }
        .sheet(isPresented: $showAbout) {
            AboutView()
        }

        // Klasör adı girişi — uyarı penceresi yerine sheet (iOS 16.1'de klavye
        // uyarı içinde açılmadığı için alan odaklamalı sheet kullanıyoruz)
        .sheet(item: $folderNameSheet) { request in
            FolderNameSheet(
                title: request.title,
                confirmTitle: request.confirmTitle,
                initialName: request.initialName
            ) { name in
                switch request.kind {
                case .create:
                    if store.addFolder(name) {
                        selectedFolder = name
                        return true
                    }
                case .rename(let old):
                    if store.renameFolder(from: old, to: name) {
                        if selectedFolder == old {
                            selectedFolder = name
                        }
                        return true
                    }
                }
                return false
            }
        }
        .alert("Hata", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("Tamam", role: .cancel) {
                errorMessage = nil
            }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var documentListView: some View {
        VStack(spacing: 0) {
            folderBarView

            Divider()

            ScrollView {
                LazyVStack(spacing: 10) {
                    HStack {
                        Text(selectedFolder == "Tümü" ? "Tüm Belgeler" : selectedFolder)
                            .font(.caption.weight(.bold))
                            .foregroundColor(turquoiseDark)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                    ForEach(filteredRecents) { document in
                        documentRow(for: document)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(turquoisePrimary.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .padding(.horizontal, 12)
                    }
                }
                .padding(.bottom, 16)
            }
        }
        // "Tümü"nde silme: kütüphaneden + uygulama deposundan kalıcı silme (onaylı)
        .alert(
            isEn ? "Delete File" : "Dosyayı Sil",
            isPresented: Binding(
                get: { deleteDocConfirm != nil },
                set: { if !$0 { deleteDocConfirm = nil } }
            ),
            presenting: deleteDocConfirm
        ) { document in
            Button(isEn ? "Delete" : "Sil", role: .destructive) {
                store.remove(document)
            }
            Button(isEn ? "Cancel" : "İptal", role: .cancel) { }
        } message: { document in
            Text(isEn
                 ? "\"\(document.name)\" will be removed from the library and deleted from app storage."
                 : "\"\(document.name)\" kütüphaneden kaldırılacak ve uygulama deposundan da silinecek.")
        }
        // Diğer klasörlerde silme: depodan tamamen sil ya da "Tümü"ne taşı
        .alert(
            isEn ? "Delete" : "Sil",
            isPresented: Binding(
                get: { folderDeleteDoc != nil },
                set: { if !$0 { folderDeleteDoc = nil } }
            ),
            presenting: folderDeleteDoc
        ) { document in
            Button(isEn ? "Move to All" : "Tümü'ne Taşı") {
                store.moveOutOfFolder(document)
            }
            Button(isEn ? "Delete from Storage" : "Depodan Tamamen Sil", role: .destructive) {
                store.remove(document)
            }
            Button(isEn ? "Cancel" : "İptal", role: .cancel) { }
        } message: { document in
            Text(isEn
                 ? "Delete \"\(document.name)\" permanently, or just remove it from this folder to All?"
                 : "\"\(document.name)\" depodan tamamen silinsin mi, yoksa yalnızca bu klasörden silinip \"Tümü\"ye mi atılsın?")
        }
    }


    
   
    
    private var folderBarView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(folderOptions, id: \.self) { folder in
                    folderChip(folder)
                        .contextMenu {
                            if folder != "Tümü" {
                                Button {
                                    folderNameSheet = FolderNameRequest(
                                        kind: .rename(folder),
                                        initialName: folder,
                                        title: isEn ? "Rename Folder" : "Klasörü Yeniden Adlandır",
                                        confirmTitle: isEn ? "Rename" : "Değiştir"
                                    )
                                } label: {
                                    Label(isEn ? "Rename" : "Yeniden Adlandır", systemImage: "pencil")
                                }

                                let isEmpty = store.folderDocumentCount(folder) == 0
                                Button(role: .destructive) {
                                    deleteFolder(folder)
                                } label: {
                                    Label(
                                        isEmpty
                                            ? (isEn ? "Delete Folder" : "Klasörü Sil")
                                            : (isEn ? "Delete Folder (moves documents to All)" : "Klasörü Sil (belgeleri Tümü'ne taşır)"),
                                        systemImage: "trash"
                                    )
                                }
                            }
                        }
                }

                // Sonda bekleyen "+": her zaman en sağda, yeni klasör oluşturmak için
                Button {
                    folderNameSheet = FolderNameRequest(
                        kind: .create,
                        initialName: isEn ? "New Folder" : "Yeni Klasör",
                        title: isEn ? "New Folder" : "Yeni Klasör",
                        confirmTitle: isEn ? "Create" : "Oluştur"
                    )
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(turquoisePrimary)
                }
                .accessibilityLabel(isEn ? "New Folder" : "Yeni Klasör")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        // Dolu klasör silme onayı: belgeler "Tümü"ne taşınır, klasör kalkar
        .alert(
            isEn ? "Delete Folder" : "Klasörü Sil",
            isPresented: Binding(
                get: { deleteFolderTarget != nil },
                set: { if !$0 { deleteFolderTarget = nil } }
            ),
            presenting: deleteFolderTarget
        ) { folder in
            Button(isEn ? "Delete" : "Sil", role: .destructive) {
                performDeleteFolder(folder)
            }
            Button(isEn ? "Cancel" : "İptal", role: .cancel) { }
        } message: { folder in
            let count = store.folderDocumentCount(folder)
            Text(isEn
                 ? "\"\(folder)\" will be deleted. Its \(count) document(s) will be moved to All — no files are lost."
                 : "\"\(folder)\" klasörü silinecek. İçindeki \(count) belge \"Tümü\"ye taşınacak — hiçbir dosya kaybolmaz.")
        }
    }

    private func folderChip(_ folder: String) -> some View {
        Button {
            selectedFolder = folder
        } label: {
            Text(folder)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    selectedFolder == folder
                    ? AnyShapeStyle(LinearGradient(colors: [turquoisePrimary, turquoiseBright], startPoint: .leading, endPoint: .trailing))
                    : AnyShapeStyle(turquoisePrimary.opacity(0.10)),
                    in: Capsule()
                )
                .foregroundColor(selectedFolder == folder ? .white : turquoiseDark)
        }
        .buttonStyle(.plain)
    }

    private func deleteFolder(_ folder: String) {
        // Boş klasör → onaysız sil; dolu klasör → belgeleri "Tümü"ne taşıyacak onay
        if store.folderDocumentCount(folder) == 0 {
            performDeleteFolder(folder)
        } else {
            deleteFolderTarget = folder
        }
    }

    private func performDeleteFolder(_ folder: String) {
        // İçindeki belgeleri klasörsüz yap ("Tümü"ne at) — dosyalar silinmez
        for document in store.recents where document.folder == folder {
            store.moveOutOfFolder(document)
        }
        store.removeFolder(folder)
        if selectedFolder == folder {
            selectedFolder = "Tümü"
        }
    }
    
    private func documentRow(for document: RecentDocument) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                // OKUMA GİRİŞİ: yalnızca simgeye dokununca kitap açılır
                Button {
                    openReader(document, page: nil, autoRead: false)
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(turquoisePrimary.opacity(0.15))
                            .frame(width: 40, height: 40)
                        // "Dokun" imalı ikon: kısa basmanın kitabı açtığı yer burası
                        Image(systemName: "hand.tap")
                            .foregroundColor(turquoisePrimary)
                            .font(.title3)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isEn ? "Tap to read" : "Okumak için dokun")

                VStack(alignment: .leading, spacing: 3) {
                    Text(document.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        // Klasör rozeti (klasörsüz belgelerde görünmez)
                        if let folder = document.folder {
                            Text(folder)
                                .font(.caption2.weight(.medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(turquoiseBright.opacity(0.18), in: Capsule())
                                .foregroundColor(turquoiseDark)
                        }

                        // Kitapta bölüm varsa haberdar et; yoksa "bölümsüz" bilgisi ver
                        if let chapters = chapterLibrary.chapters(forName: document.name) {
                            if chapters.isEmpty {
                                Text(isEn ? "No chapters" : "Bölümsüz")
                                    .font(.caption2.weight(.medium))
                                    .lineLimit(1)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.gray.opacity(0.18), in: Capsule())
                                    .foregroundColor(.secondary)
                            } else {
                                Label("\(chapters.count)", systemImage: "list.bullet.rectangle.fill")
                                    .font(.caption2.weight(.bold))
                                    .lineLimit(1)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(turquoisePrimary.opacity(0.16), in: Capsule())
                                    .foregroundColor(turquoisePrimary)
                            }
                        }

                        // Kaldığınız sayfa (dinlemeye/okumaya devam ipucu)
                        if let page = store.lastPage(forName: document.name)
                            ?? CloudSyncService.shared.lastPage(for: document.name),
                           page > 0 {
                            Text("Sayfa \(page + 1)'de kaldınız")
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(turquoisePrimary.opacity(0.16), in: Capsule())
                                .foregroundColor(turquoisePrimary)
                        }
                    }
                }

                Spacer()

                // Okuma ipucu — dokununca simgeyle aynı işi yapar (kitabı açar)
                Button {
                    openReader(document, page: nil, autoRead: false)
                } label: {
                    Text(isEn ? "Tap to read" : "Dokun & Oku")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(turquoisePrimary.opacity(0.85))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(turquoisePrimary.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)

            // Hızlı okuma aksiyonları — bölüm olsun olmasın HER kitapta görünür
            HStack(spacing: 8) {
                if let chapters = chapterLibrary.chapters(forName: document.name),
                   !chapters.isEmpty {
                    rowAction(
                        title: isEn ? "Open Chapters & Read" : "Bölümleri Aç & Oku",
                        icon: "list.bullet.rectangle.fill"
                    ) {
                        chaptersSheetDoc = document
                    }
                }

                // Kaldığınız yerden okumaya başla
                rowAction(
                    title: isEn ? "Read" : "Oku",
                    icon: "book.fill"
                ) {
                    let resume = store.lastPage(forName: document.name)
                        ?? CloudSyncService.shared.lastPage(for: document.name)
                    openReader(document, page: resume, autoRead: true)
                }

                // Baştan sonuna kadar kesintisiz oku
                rowAction(
                    title: isEn ? "Read All" : "Tamamını Oku",
                    icon: "play.fill"
                ) {
                    openReader(document, page: nil, autoRead: true)
                }
            }
            .padding(.leading, 52) // dosya ikonuyla hizalı
        }
        .onAppear {
            // Görünür satırlar için bölümleri arka planda tara (bir kez)
            if let url = store.resolve(document) {
                chapterLibrary.ensureChapters(for: url)
            }
        }
        .contextMenu {
            Button {
                moveDoc = document
            } label: {
                Label(isEn ? "Move to Folder…" : "Klasöre Taşı…", systemImage: "folder.and.arrow")
            }
            ForEach(folderOptions.filter { $0 != "Tümü" }, id: \.self) { folder in
                Button(folder) {
                    store.move(document, toFolder: folder)
                }
            }
            Button(isEn ? "New Folder..." : "Yeni Klasör...") {
                folderNameSheet = FolderNameRequest(
                    kind: .create,
                    initialName: isEn ? "New Folder" : "Yeni Klasör",
                    title: isEn ? "New Folder" : "Yeni Klasör",
                    confirmTitle: isEn ? "Create" : "Oluştur"
                )
            }
            Divider()
            Button(role: .destructive) {
                if selectedFolder == "Tümü" {
                    deleteDocConfirm = document
                } else {
                    folderDeleteDoc = document
                }
            } label: {
                Label(isEn ? "Delete..." : "Sil…", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading) {
            Button {
                moveDoc = document
            } label: {
                Label(isEn ? "Move" : "Taşı", systemImage: "folder.and.arrow")
            }
            .tint(turquoisePrimary)
        }
        .swipeActions {
            Button(role: .destructive) {
                if selectedFolder == "Tümü" {
                    // "Tümü": kütüphane + uygulama deposundan kalıcı silme (onaylı)
                    deleteDocConfirm = document
                } else {
                    // Diğer klasörler: depodan sil ya da "Tümü"ne taşı
                    folderDeleteDoc = document
                }
            } label: {
                Label("Sil", systemImage: "trash")
            }
        }
    }

    private func rowAction(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(turquoisePrimary.opacity(0.13), in: Capsule())
                .foregroundColor(turquoiseDark)
        }
        .buttonStyle(.plain)
    }
    
    private var emptyState: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(turquoisePrimary.opacity(0.12))
                    .frame(width: 100, height: 100)
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 44))
                    .foregroundColor(turquoisePrimary)
            }
            
            Text("Henüz belge açılmadı")
                .font(.title3.weight(.bold))
                .foregroundColor(turquoiseDark)
            
            Text("PDF seçmek için sağ üstteki + düğmesine dokunun.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            
            Button {
                showPicker = true
            } label: {
                Label("PDF Dosyası Seç", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(colors: [turquoisePrimary, turquoiseBright], startPoint: .leading, endPoint: .trailing),
                        in: Capsule()
                    )
                    .shadow(color: turquoisePrimary.opacity(0.35), radius: 6, x: 0, y: 3)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    /// Okuyucuyu istenen sayfadan (ve istenirse hemen okuyarak) açar
    private func openReader(_ document: RecentDocument, page: Int?, autoRead: Bool) {
        if let url = store.resolve(document) {
            pendingInitialPage = page
            pendingAutoRead = autoRead
            selectedURL = url
        } else {
            errorMessage = "Belge açılamadı. Dosya taşınmış veya silinmiş olabilir."
        }
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

// Belgeyi başka klasöre taşıma ekranı
private struct MoveToFolderSheet: View {
    let document: RecentDocument
    let currentFolder: String?
    let folderNames: [String]
    let onMove: (String?) -> Void

    @EnvironmentObject private var store: DocumentStore
    @Environment(\.dismiss) private var dismiss
    @State private var newFolderName = ""
    @State private var createError: String?

    private var isEn: Bool {
        UserDefaults.standard.string(forKey: "appLanguage") == "en"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        onMove(nil)
                    } label: {
                        Label(
                            isEn ? "No Folder (only in All)" : "Klasörsüz (yalnızca Tümü)",
                            systemImage: "folder.badge.minus"
                        )
                    }
                    .disabled(currentFolder == nil)
                }

                Section(isEn ? "Move to Folder" : "Klasöre Taşı") {
                    if folderNames.isEmpty {
                        Text(isEn ? "No folders yet. Create one below." : "Henüz klasör yok. Aşağıdan oluşturun.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(folderNames, id: \.self) { name in
                        Button {
                            onMove(name)
                        } label: {
                            HStack {
                                Label(name, systemImage: "folder")
                                Spacer()
                                if name == currentFolder {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(Color(red: 0.05, green: 0.62, blue: 0.68))
                                }
                            }
                        }
                        .disabled(name == currentFolder)
                    }
                }

                Section(isEn ? "New Folder" : "Yeni Klasör") {
                    HStack {
                        TextField(isEn ? "Folder name" : "Klasör adı", text: $newFolderName)
                        Button(isEn ? "Create & Move" : "Oluştur & Taşı") {
                            let name = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
                            if store.addFolder(name) {
                                onMove(name)
                            } else {
                                createError = isEn
                                    ? "This name is invalid or already exists."
                                    : "Bu isim kullanılamıyor (boş veya zaten var)."
                            }
                        }
                        .disabled(newFolderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    if let createError {
                        Text(createError)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle(isEn ? "Move to Folder" : "Klasöre Taşı")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isEn ? "Close" : "Kapat") { dismiss() }
                }
            }
        }
    }
}

// Kitap listesinden açılan bölüm listesi (PDF'i bir kez arka planda yükler)
private struct ChapterSheet: View {
    let document: RecentDocument
    let onSelectPage: (Int) -> Void
    let onListenPage: (Int) -> Void

    @EnvironmentObject private var store: DocumentStore
    @State private var pdfDoc: PDFDocument?
    @State private var loadFailed = false

    var body: some View {
        if let pdfDoc {
            BookmarksView(
                document: pdfDoc,
                documentName: document.name,
                onSelectPage: onSelectPage,
                onListenPage: onListenPage,
                initialMode: .chapters
            )
        } else if loadFailed {
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 40))
                    .foregroundStyle(.secondary)
                Text("Belge açılamadı.")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ProgressView("Bölümler hazırlanıyor…")
                .onAppear {
                    guard pdfDoc == nil else { return }
                    guard let url = store.resolve(document) else {
                        loadFailed = true
                        return
                    }
                    DispatchQueue.global(qos: .userInitiated).async {
                        let doc = PDFDocument(url: url)
                        DispatchQueue.main.async {
                            if let doc {
                                pdfDoc = doc
                            } else {
                                loadFailed = true
                            }
                        }
                    }
                }
        }
    }
}

// Klasör adı girişi isteği (oluştur / yeniden adlandır)
struct FolderNameRequest: Identifiable {
    enum Kind {
        case create
        case rename(String)
    }
    let id = UUID()
    let kind: Kind
    let initialName: String
    let title: String
    let confirmTitle: String
}

// Klasör adı giriş sheet'i — sheet içindeki TextField klavyeyi güvenle açar
// (iOS 16.1'de UIAlertController içindeki alan klavye açmıyordu)
private struct FolderNameSheet: View {
    let title: String
    let confirmTitle: String
    let initialName: String
    let onSubmit: (String) -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var errorText: String?

    init(
        title: String,
        confirmTitle: String,
        initialName: String,
        onSubmit: @escaping (String) -> Bool
    ) {
        self.title = title
        self.confirmTitle = confirmTitle
        self.initialName = initialName
        self.onSubmit = onSubmit
        _name = State(initialValue: initialName)
    }

    private var isEn: Bool {
        UserDefaults.standard.string(forKey: "appLanguage") == "en"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(isEn ? "Folder name" : "Klasör adı") {
                    // iOS 16.1'de sheet içinde @FocusState klavyeyi açmıyordu;
                    // kendiliğinden odaklanan UITextField kullanılıyor
                    AutoFocusTextField(
                        text: $name,
                        placeholder: isEn ? "Folder name" : "Klasör adı",
                        onDone: { submit() }
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let errorText {
                    Section {
                        Text(errorText)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isEn ? "Cancel" : "İptal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmTitle) { submit() }
                }
            } // toolbar kapanıyor
        } // NavigationStack kapanıyor
    } // var body kapanıyor

    private func submit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorText = isEn ? "Name cannot be empty." : "İsim boş olamaz."
            return
        }
        if onSubmit(trimmed) {
            dismiss()
        } else {
            errorText = isEn
                ? "This name is invalid or already exists."
                : "Bu isim kullanılamıyor (boş veya zaten var)."
        }
    }
}

// Sayfaya açılınca kendiliğinden odaklanan, klavyeyi doğrudan açan textField.
// iOS 16.1'de sheet içindeki SwiftUI TextField + @FocusState klavyeyi
// açmadığı için UIKit tabanlı çözüm kullanılıyor.
struct AutoFocusTextField: UIViewRepresentable {
    @Binding var text: String
    var placeholder: String = ""
    var keyboardType: UIKeyboardType = .default
    var font: UIFont? = nil
    var textAlignment: NSTextAlignment = .natural
    var onDone: (() -> Void)?

    func makeUIView(context: Context) -> FocusingTextField {
        let field = FocusingTextField()
        field.placeholder = placeholder
        field.text = text
        field.font = font ?? UIFont.preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = (font == nil)
        field.keyboardType = keyboardType
        field.textAlignment = textAlignment
        field.returnKeyType = .done
        field.clearButtonMode = .whileEditing
        field.autocapitalizationType = .words
        field.autocorrectionType = .no
        field.delegate = context.coordinator
        field.onFocus = { [weak field] in
            // Yazmaya hemen başlansın: doluysa metnin tamamını seç
            DispatchQueue.main.async {
                field?.selectAll(nil)
            }
        }
        return field
    }

    func updateUIView(_ field: FocusingTextField, context: Context) {
        if field.text != text { field.text = text }
        if field.placeholder != placeholder { field.placeholder = placeholder }
        if field.keyboardType != keyboardType { field.keyboardType = keyboardType }
        if field.textAlignment != textAlignment { field.textAlignment = textAlignment }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        private let parent: AutoFocusTextField
        init(_ parent: AutoFocusTextField) { self.parent = parent }

        // Sheet'in onAppear'ından metin alanını odaklamak için yardımcı metod
        func focus() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.textField?.becomeFirstResponder()
            }
        }
        
        // TextField referansını saklamak ve odaklandığını bildirmek için
        var textField: UITextField?
        
        func textFieldDidChangeSelection(_ textField: UITextField) {
            let value = textField.text ?? ""
            if parent.text != value {
                parent.text = value
            }
            // TextField referansını sakla
            self.textField = textField
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            parent.onDone?()
            return true
        }
    }
}

// Pencereye bağlandığında ilk yanıt verici olabilen UITextField
final class FocusingTextField: UITextField {
    var onFocus: (() -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.window != nil else { return }
            if self.becomeFirstResponder() {
                self.onFocus?()
            }
        }
    }
}

import SwiftUI
import PDFKit
import AVFoundation
import UIKit

struct ReaderView: View {
    let url: URL
    var onClose: (() -> Void)? = nil
    // Liste aksiyonlarından gelirken hangi sayfadan / hemen okuyarak açılacağı
    var initialPage: Int? = nil
    var autoRead: Bool = false

    @EnvironmentObject private var store: DocumentStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var chapterLibrary = ChapterLibrary.shared

    @State private var document: PDFDocument?
    @State private var pdfView: PDFView?
    @State private var currentPage = 0
    @State private var readingMode: ReadingMode = .normal
    @State private var pendingCloudPage: Int?
    @State private var showSearch = false
    @State private var searchText = ""
    @State private var searchResults: [PDFSelection] = []
    @State private var currentResultIndex = 0
    @State private var showThumbnails = false
    @State private var showGoToPage = false
    @State private var gotoPageText = ""

    @State private var showOCR = false
    @State private var ocrText = ""
    @State private var isOCRRunning = false

    // Otomatik OCR'lı seslendirme: metni olmayan sayfalar OCR ile okunur
    @State private var isPreparingSpeech = false
    @State private var ocrSpeechCache: [Int: String] = [:]
    @State private var speechGeneration = 0
    /// Seslendirmenin kendisiyle açılan sayfa (kullanıcı değişimiyle karıştırmamak için)
    @State private var speechDrivenPage: Int? = nil
    /// Kaydırma sırasında tekrar okumayı bekleten kısa gecikme görevi
    @State private var speechRestartTask: Task<Void, Never>? = nil
    // Renk paleti
    var turquoisePrimary: Color {
        Color(red: 0.05, green: 0.62, blue: 0.68)
    }
    // Kelime vurgusu takibi (PDF sayfası üzerinde sarı vurgu)
    @State private var spokenText: String = ""
    @State private var currentHighlightedRange: NSRange?
    @State private var speakingPageIndex: Int?

    @State private var showVoiceSettings = false
    @State private var showBookmarks = false
    @State private var bookmarksMode: BookmarksView.Mode = .bookmarks
    // Kapatılan bölüm bildirimleri (kitap adına göre kalıcı)
    @AppStorage("chapterHintHiddenBooks") private var chapterHintHiddenBooks = ""
    @State private var shareURL: URL?

    @State private var errorMessage: String?

    @State private var isContinuousReading = false
    @State private var bookmarkRefresh = false

    private var nightMode: Bool { readingMode == .dark }

    var body: some View {
        VStack(spacing: 10) {
            // 1. AYRI PENCERE: Üst Bar (2 satır: ikonlar + isimler)
            topBarWindow

            // 2. ANA ÇERÇEVE: PDF ve Alt Araçlar
            mainContentFrame
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(backgroundForReadingMode.ignoresSafeArea())
   
       
        .onAppear {
            if document == nil {
                // Önceki okuma oturumunun artıklarını temizle
                SpeechService.shared.stop()
                isContinuousReading = false
                clearSpokenHighlight()

                // "Tamamını Oku" → baştan; değilse seçili sayfa ya da kayıtlı konum
                if autoRead && initialPage == nil {
                    pendingCloudPage = 0
                } else {
                    pendingCloudPage = initialPage ?? resumePageForCurrentDocument()
                }
                ChapterLibrary.shared.ensureChapters(for: url) // bölüm bildirimi için
                loadDocument()

                // Listeden "Tamamını Oku" / bölüm seçimiyle geldiyse hemen okumaya başla
                if autoRead {
                    isContinuousReading = true
                    speakPage(at: initialPage ?? 0)
                }
            }
        }
        .onChange(of: url) { newURL in
            speechRestartTask?.cancel()
            speechDrivenPage = nil
            SpeechService.shared.setReadingLanguage(nil)
            SpeechService.shared.setDocument(nil)
            stopSpeaking()
            currentPage = 0
            pendingCloudPage = CloudSyncService.shared.lastPage(for: newURL.lastPathComponent)
                ?? store.lastPage(forName: newURL.lastPathComponent)
            loadDocument()
        }
        .onChange(of: currentPage) { newValue in
            // Sayfa değiştikçe konumu kaydet (liste + iCloud)
            persistPosition(newValue)
            // Ses kendi sayfasına geçtiyse dokunma; aksi halde kullanıcı sayfayı
            // değiştirdi → eski sesi kes ve yeni sayfadan devam et
            if speechDrivenPage == newValue {
                speechDrivenPage = nil
            } else {
                handleUserPageChange(to: newValue)
            }
        }
        .onDisappear {
            speechRestartTask?.cancel()
            SpeechService.shared.setReadingLanguage(nil)
            SpeechService.shared.setDocument(nil)
            stopSpeaking()
        }
        .onChange(of: currentHighlightedRange) { range in
            // PDF üzerindeki sarı vurguyu ana iş parçacığında güncelle
            updatePDFHighlight(range)
        }
        .sheet(isPresented: $showVoiceSettings) {
            VoiceSettingsView(
                documentName: url.lastPathComponent,
                readingLanguage: SpeechService.shared.readingLanguage
            )
        }
        .onChange(of: showVoiceSettings) { isPresented in
            // Ayarlardan uygulama dili değiştirildiyse belirsiz belgelerde yeni dili uygula
            if !isPresented, let document {
                applyReadingLanguage(for: document)
            }
        }
        .sheet(isPresented: $showBookmarks) {
            if let document {
                BookmarksView(
                    document: document,
                    documentName: url.lastPathComponent,
                    onSelectPage: { pageIndex in
                        showBookmarks = false
                        jump(to: pageIndex)
                    },
                    onListenPage: { pageIndex in
                        // Sesli kitap modu: seçili bölümden başla, sayfa sayfa sonuna kadar dinlet
                        showBookmarks = false
                        isContinuousReading = true
                        speakPage(at: pageIndex)
                    },
                    initialMode: bookmarksMode
                )
            }
        }
        .sheet(isPresented: $showOCR) {
            OCRResultView(text: $ocrText, isRunning: isOCRRunning)
        }
        .sheet(item: $shareURL) { fileURL in
            ShareSheet(items: [fileURL])
        }
    }

    // Üst Bar (2 satır: ikonlar üstte, isimler altta)
    private var topBarWindow: some View {
        VStack(spacing: 4) {
            // Üst satır: Geri/Seç butonu + 8 buton ikonu
            HStack(spacing: 0) {
                // Geri/Seç butonu
                Button {
                    if let onClose {
                        onClose()
                    } else {
                        dismiss()
                    }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 24, weight: .semibold))
                        Text("Seç")
                            .font(.system(size: 8, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)

                // 8 buton - ikonlar üstte (büyük), isimler altta (küçük)
                ForEach(topBarButtons, id: \.id) { button in
                    Button {
                        button.action()
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: button.icon)
                                .font(.system(size: 24, weight: .semibold))
                            Text(button.label)
                                .font(.system(size: 8, weight: .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.08), radius: 6, x: 0, y: 3)
    }

    // 8 buton tanımı
    private var topBarButtons: [TopBarButton] {
        [
            TopBarButton(id: "ocr", icon: "text.viewfinder", label: "OCR") {
                runOCR(currentPageOnly: true)
            },
            TopBarButton(id: "share", icon: "square.and.arrow.up", label: "Paylaş") {
                exportPDF()
            },
            TopBarButton(id: "voice", icon: isContinuousReading ? "speaker.wave.2.fill" : "speaker.wave.2", label: "Seslendir") {
                // Gerçekten ses çıkıyorsa durdur; bayrak takılı kalmışsa yeniden başlat
                if isContinuousReading && SpeechService.shared.isSpeaking {
                    stopSpeaking()
                } else {
                    isContinuousReading = false
                    speakCurrentPage()
                }
            },
            TopBarButton(id: "voiceSettings", icon: "slider.horizontal.3", label: "Ayar") {
                showVoiceSettings = true
            },
            TopBarButton(id: "bookmark", icon: BookmarkStore.shared.isBookmarked(page: currentPage, documentName: url.lastPathComponent) ? "star.fill" : "star", label: "Fav") {
                BookmarkStore.shared.toggle(page: currentPage, documentName: url.lastPathComponent)
                bookmarkRefresh.toggle()
            },
            TopBarButton(id: "bookmarks", icon: "list.star", label: "Yer İmleri") {
                bookmarksMode = .bookmarks
                showBookmarks = true
            },
            TopBarButton(id: "search", icon: showSearch ? "magnifyingglass.circle.fill" : "magnifyingglass", label: "Arama") {
                showSearch.toggle()
                if !showSearch {
                    searchText = ""
                    searchResults = []
                }
            },
            TopBarButton(id: "readingMode", icon: readingMode.systemImage, label: "Mod") {
                // Cycle through reading modes
                switch readingMode {
                case .normal: readingMode = .sepia
                case .sepia: readingMode = .dark
                case .dark: readingMode = .normal
                }
            }
        ]
    }

    // Ana Çerçeve (PDF Görüntüleyici Alanı)
    private var mainContentFrame: some View {
        VStack(spacing: 0) {
            if showSearch {
                searchBar
            }

            ZStack {
                PDFKitView(
                    document: document,
                    pdfView: $pdfView,
                    currentPage: $currentPage,
                    nightMode: nightMode,
                    searchSelection: currentSearchSelection,
                    resumePage: pendingCloudPage,
                    onPDFViewReady: { view in
                        if pdfView !== view { pdfView = view }
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if readingMode == .sepia {
                    Color(red: 0.93, green: 0.87, blue: 0.75).opacity(0.22)
                        .blendMode(.multiply)
                        .allowsHitTesting(false)
                } else if readingMode == .dark {
                    Color.black.opacity(0.30)
                        .blendMode(.multiply)
                        .allowsHitTesting(false)
                }

                // Taranmış sayfa: otomatik OCR çalışırken kısa gösterge
                if isPreparingSpeech {
                    VStack(spacing: 8) {
                        ProgressView()
                        Text(isEn ? "Scanning page for reading…" : "Sayfa taranıyor, okumaya hazırlanıyor…")
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                    .allowsHitTesting(false)
                }

                // Bölüm bildirimi: bölüm varsa yönlendir, yoksa nedenini söyle
                if let chapters = chapterLibrary.chapters(forName: url.lastPathComponent),
                   !chapterHintHiddenNames.contains(url.lastPathComponent) {
                    chapterHintBand(chapters: chapters)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Alt sayfa göstergesi — dokununca "Sayfaya Git" ekranı açılır
            pageIndicatorBar

            if showThumbnails, let document {
                thumbnailStrip(document: document)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)
        // Bilgi/hata bildirimi (ör. "Bu sayfada okunacak metin bulunamadı.")
        .overlay(alignment: .bottom) {
            if let message = errorMessage {
                Text(message)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                    .padding(.bottom, 44)
                    .task(id: message) {
                        try? await Task.sleep(nanoseconds: 2_500_000_000)
                        if errorMessage == message {
                            errorMessage = nil
                        }
                    }
            }
        }
    }

    private var isEn: Bool {
        UserDefaults.standard.string(forKey: "appLanguage") == "en"
    }

    // Bölüm bildirimi bandı: bölüm varsa "N bölüm bulundu" + Aç,
    // bölüm yoksa "başlık bulunamadı" bilgisi. ✕ o kitap için kalıcı kapatır.
    @ViewBuilder
    private func chapterHintBand(chapters: [PDFChapter]) -> some View {
        HStack(spacing: 8) {
            if chapters.isEmpty {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(.secondary)
                Text(isEn
                     ? "No chapter headings found in this book"
                     : "Bu kitapta bölüm başlığı bulunamadı")
                    .font(.caption.weight(.medium))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                Image(systemName: "list.bullet.rectangle.fill")
                    .foregroundColor(Color(red: 0.05, green: 0.62, blue: 0.68))
                Text(isEn
                     ? "\(chapters.count) chapters found — read chapter by chapter"
                     : "\(chapters.count) bölüm bulundu — bölüm bölüm okuyun")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 4)

            if !chapters.isEmpty {
                Button(isEn ? "Open" : "Aç") {
                    bookmarksMode = .chapters
                    showBookmarks = true
                }
                .font(.caption.weight(.bold))
            }

            Button {
                hideChapterHint(for: url.lastPathComponent)
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
            }
            .accessibilityLabel(isEn ? "Dismiss" : "Kapat")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var chapterHintHiddenNames: Set<String> {
        Set(chapterHintHiddenBooks.split(separator: "|").map(String.init))
    }

    private func hideChapterHint(for name: String) {
        var names = chapterHintHiddenNames
        names.insert(name)
        chapterHintHiddenBooks = names.sorted().joined(separator: "|")
    }

    // Alt gezinme çubuğu: ⏮ ◀ [Sayfa X/Y] ▶ ⏭ — hepsi simge, yazı yok
    private var pageIndicatorBar: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 4)

            // ⏮ Başa dön (sayfa 1)
            navIconButton(
                icon: "backward.end.fill",
                label: isEn ? "Go to start" : "Başa dön",
                enabled: currentPage > 0
            ) {
                jump(to: 0)
            }

            // ◀ Önceki sayfa
            navIconButton(
                icon: "chevron.backward",
                label: isEn ? "Previous page" : "Önceki sayfa",
                enabled: currentPage > 0
            ) {
                jump(to: currentPage - 1)
            }

            // Sayfa göstergesi → dokununca "Sayfaya Git" ekranı açılır
            Button {
                gotoPageText = "\(currentPage + 1)"
                showGoToPage = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "number.circle.fill")
                    Text("Sayfa \(currentPage + 1) / \(document?.pageCount ?? 0)")
                        .monospacedDigit()
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isEn ? "Go to page" : "Sayfaya git")

            // ▶ Sonraki sayfa
            navIconButton(
                icon: "chevron.forward",
                label: isEn ? "Next page" : "Sonraki sayfa",
                enabled: currentPage < (document?.pageCount ?? 1) - 1
            ) {
                jump(to: currentPage + 1)
            }

            // ⏭ Sona git (son sayfa)
            navIconButton(
                icon: "forward.end.fill",
                label: isEn ? "Go to end" : "Sona git",
                enabled: currentPage < (document?.pageCount ?? 1) - 1
            ) {
                jump(to: (document?.pageCount ?? 1) - 1)
            }

            Spacer(minLength: 4)
        }
        .padding(.top, 6)
        .sheet(isPresented: $showGoToPage) {
            goToPageSheet
        }
    }

    /// Metinsiz, simge tabanlı sayfa gezinme düğmesi (duruma göre pasifleşir)
    private func navIconButton(icon: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 36, height: 30)
                .background(.regularMaterial, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    private var goToPageSheet: some View {
        NavigationStack {
            Form {
                Section("Sayfaya Git") {
                    HStack {
                        AutoFocusTextField(
                            text: $gotoPageText,
                            placeholder: "Sayfa numarası",
                            keyboardType: .numberPad,
                            font: .systemFont(ofSize: 20, weight: .semibold),
                            textAlignment: .center
                        )
                        .frame(maxWidth: .infinity)
                        Text("/ \(document?.pageCount ?? 0)")
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        jumpToEnteredPage()
                    } label: {
                        Label("Bu Sayfaya Git", systemImage: "arrow.right")
                    }
                    .disabled(Int(gotoPageText.trimmingCharacters(in: .whitespaces)) == nil)
                }

                Section("Hızlı Geçiş") {
                    Button("İlk sayfa (1)") { jump(to: 0) }
                    if let document, document.pageCount > 1 {
                        Button("Son sayfa (\(document.pageCount))") { jump(to: document.pageCount - 1) }
                    }
                }
            }
            .navigationTitle("Sayfaya Git")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { showGoToPage = false }
                }
            }
        }
    }

    private func jumpToEnteredPage() {
        guard let number = Int(gotoPageText.trimmingCharacters(in: .whitespaces)) else { return }
        jump(to: number - 1)
    }

    /// Belirtilen sayfaya atlar; konum otomatik kaydedilir (yeniden açınca buradan devam)
    private func jump(to index: Int) {
        guard let document, document.pageCount > 0 else { return }
        let clamped = min(max(index, 0), document.pageCount - 1)
        guard let page = document.page(at: clamped) else { return }
        // Bu bir kullanıcı hamlesi: sesin kendi sayfa geçişi olarak sayılmasın
        speechDrivenPage = nil
        pdfView?.go(to: page)
        currentPage = clamped
        showGoToPage = false
    }

    private var backgroundForReadingMode: Color {
        switch readingMode {
        case .dark:
            return Color.black
        case .sepia:
            return Color(red: 0.96, green: 0.92, blue: 0.84)
        default:
            return Color(.systemGroupedBackground)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            TextField("Belgede ara...", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .submitLabel(.search)
                .onSubmit(performSearch)
                .autocorrectionDisabled()

            if !searchResults.isEmpty {
                Text("\(currentResultIndex + 1)/\(searchResults.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Button { nextResult() } label: { Image(systemName: "chevron.down") }
                .disabled(searchResults.isEmpty)

            Button { previousResult() } label: { Image(systemName: "chevron.up") }
                .disabled(searchResults.isEmpty)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var currentSearchSelection: PDFSelection? {
        guard !searchResults.isEmpty else { return nil }
        return searchResults[currentResultIndex]
    }

    private func loadDocument() {
        guard let doc = PDFDocument(url: url) else {
            errorMessage = "PDF açılamadı."
            return
        }
        document = doc
        let documentName = url.lastPathComponent
        SpeechService.shared.setDocument(documentName)
        // Eski sürümden kalan tekil ses tercihi, yeni kitaba taşınmasın
        UserDefaults.standard.removeObject(forKey: "preferredVoiceIdentifier")
        applyReadingLanguage(for: doc)
        ocrSpeechCache.removeAll() // yeni belge → eski OCR sonuçları geçersiz
        speechGeneration += 1      // bekleyen OCR'ı iptal et
        speechDrivenPage = nil
        isPreparingSpeech = false
        clearSpokenHighlight()
        store.add(url: url)

        if let pendingCloudPage, pendingCloudPage >= 0, pendingCloudPage < doc.pageCount {
            DispatchQueue.main.async {
                if let page = doc.page(at: pendingCloudPage) {
                    self.speechDrivenPage = pendingCloudPage
                    pdfView?.go(to: page)
                    currentPage = pendingCloudPage
                }
            }
        }
    }

    /// Belge açıldığında okuma dilini bir kez belirleyip kilitle.
    /// İlk 5 sayfadan (en fazla 8000 karakter) örnek alınır; metin katmanı
    /// olmayan taranmış belgelerde arayüz dili kullanılır.
    private func applyReadingLanguage(for doc: PDFDocument) {
        var sample = ""
        for index in 0..<min(5, doc.pageCount) {
            guard let page = doc.page(at: index), let text = page.string else { continue }
            sample += text
            sample += "\n"
            if sample.count >= 8000 { break }
        }
        let language = sample.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (UserDefaults.standard.string(forKey: "appLanguage") == "en" ? "en" : "tr")
            : SpeechService.shared.detectReadingLanguage(sample: String(sample.prefix(8000)))
        SpeechService.shared.setReadingLanguage(language)

        // Bu belge için kayıtlı ses varsa yalnızca dil uyuşuyorsa koru;
        // önceki kitabın diliyle seçilmiş bir ses takılı kaldıysa sıfırla.
        let key = SpeechService.voicePreferenceKey(for: url.lastPathComponent)
        if let savedID = UserDefaults.standard.string(forKey: key),
           let voice = AVSpeechSynthesisVoice(identifier: savedID),
           !voice.language.hasPrefix(language) {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    /// Bu belge için kayıtlı okuma konumunu bul (önce yerel liste, sonra iCloud)
    private func resumePageForCurrentDocument() -> Int? {
        let name = url.lastPathComponent
        return CloudSyncService.shared.lastPage(for: name) ?? store.lastPage(forName: name)
    }

    /// Sayfa değiştikçe konumu hem yerel listeye hem iCloud'a kaydet
    private func persistPosition(_ page: Int) {
        guard let document, page >= 0, page < document.pageCount else { return }
        let name = url.lastPathComponent
        CloudSyncService.shared.setLastPage(page, for: name)
        store.updateLastPage(page, forName: name)
    }

    private func performSearch() {
        guard let document, !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            searchResults = []
            return
        }
        let query = searchText
        let locale = Locale(identifier: "tr_TR")
        var results: [PDFSelection] = []

        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex),
                  let text = page.string,
                  !text.isEmpty else { continue }

            let nsText = text as NSString
            var searchRange = NSRange(location: 0, length: nsText.length)

            while true {
                let range = nsText.range(
                    of: query,
                    options: [.caseInsensitive],
                    range: searchRange,
                    locale: locale
                )
                guard range.location != NSNotFound else { break }
                if let selection = page.selection(for: range) {
                    results.append(selection)
                }
                let nextLocation = range.location + max(range.length, 1)
                if nextLocation >= nsText.length { break }
                searchRange = NSRange(location: nextLocation, length: nsText.length - nextLocation)
            }
        }

        searchResults = results
        currentResultIndex = 0
        if let first = results.first {
            speechDrivenPage = nil
            pdfView?.setCurrentSelection(first, animate: true)
            pdfView?.go(to: first)
        }
    }

    private func nextResult() {
        guard !searchResults.isEmpty else { return }
        currentResultIndex = (currentResultIndex + 1) % searchResults.count
        goToCurrentResult()
    }

    private func previousResult() {
        guard !searchResults.isEmpty else { return }
        currentResultIndex = (currentResultIndex - 1 + searchResults.count) % searchResults.count
        goToCurrentResult()
    }

    private func goToCurrentResult() {
        let selection = searchResults[currentResultIndex]
        speechDrivenPage = nil
        pdfView?.setCurrentSelection(selection, animate: true)
        pdfView?.go(to: selection)
    }

    private func runOCR(currentPageOnly: Bool) {
        guard let document else { return }
        let isEn = UserDefaults.standard.string(forKey: "appLanguage") == "en"
        let pageAtCall = currentPage
        
        isOCRRunning = true
        showOCR = true
        ocrText = isEn ? "Scanning..." : "Taranıyor..."

        Task.detached(priority: .userInitiated) {
            let text: String
            if currentPageOnly, let page = document.page(at: pageAtCall) {
                text = await OCRService.recognizeText(on: page)
            } else {
                text = await OCRService.recognizeAll(in: document)
            }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            await MainActor.run {
                // Sonucu seslendirme önbelleğine de yaz → sonra "oku" denirse anında başlar
                if currentPageOnly, !trimmed.isEmpty {
                    ocrSpeechCache[pageAtCall] = trimmed
                }
                ocrText = trimmed.isEmpty
                    ? (isEn ? "No text found." : "Metin bulunamadı.")
                    : text
                isOCRRunning = false
            }
        }
    }

    private func exportPDF() {
        guard let document else { return }
        let baseName = url.deletingPathExtension().lastPathComponent
        let exportURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(baseName)-isaretli.pdf")
        // Önceki dışa aktarım dosyası varsa kaldır (PDFKit üzerine yazamayabilir)
        try? FileManager.default.removeItem(at: exportURL)
        if document.write(to: exportURL) {
            shareURL = exportURL
        } else {
            errorMessage = "PDF dışa aktarılamadı."
        }
    }

    private func saveDocument() {
        guard let document else { return }
        if document.write(to: url) {
            errorMessage = nil
        } else {
            errorMessage = "Belge kaydedilemedi."
        }
    }

    private func speakCurrentPage() {
        isContinuousReading = true
        speakPage(at: currentPage)
    }

    private func speakPage(at pageIndex: Int) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Ses oturumu başlatılamadı: \(error.localizedDescription)")
        }

        let isEnglish = UserDefaults.standard.string(forKey: "appLanguage") == "en"

        guard let document else { return }
        guard pageIndex >= 0, pageIndex < document.pageCount else {
            isContinuousReading = false
            errorMessage = isEnglish
                ? "Finished reading all pages."
                : "Tüm sayfalar okundu."
            return
        }
        guard let page = document.page(at: pageIndex) else { return }
        // Sayfadaki kelimeleri sarı vurgulayabilmek için metni kırpmadan kullan
        // (normalizasyon sonrası konumlar orijinal sayfaya geri eşlenir)
        let text = page.string ?? ""

        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // Metin katmanı yok (taranmış sayfa) → otomatik OCR devreye girer
            speakViaOCR(at: pageIndex, document: document, isEnglish: isEnglish)
            return
        }

        speakResolved(text, at: pageIndex, document: document, isEnglish: isEnglish)
    }

    /// Metni okuma diline göre hazırlar; sarı vurgu için konumları
    /// orijinal sayfa metnine geri eşler.
    private func prepareForSpeech(_ text: String) -> NormalizedSpeechText {
        if SpeechService.shared.shouldReadAsTurkish(text) {
            return TurkishSpeechNormalizer.normalize(text)
        }
        // İngilizce okumada Türkçe sayı/kısaltma dönüşümü yapılmaz;
        // yalnızca PDF görsel satır kırılımları boşluğa çevrilir.
        // Her kırılım 1–2 UTF-16 birim olduğundan uzunluk ve vurgu konumları aynı kalır.
        let collapsed = text.replacingOccurrences(of: "\r\n", with: "  ")
                            .replacingOccurrences(of: "\n", with: " ")
                            .replacingOccurrences(of: "\r", with: " ")
        return NormalizedSpeechText(text: collapsed, mapToOriginal: [])
    }

    /// Metni olmayan sayfayı OCR ile okuma sırasına katar (önbellek varsa anında)
    private func speakViaOCR(at pageIndex: Int, document: PDFDocument, isEnglish: Bool) {
        // Daha önce OCR edildiyse tekrar tarama
        if let cached = ocrSpeechCache[pageIndex], !cached.isEmpty {
            speakResolved(cached, at: pageIndex, document: document, isEnglish: isEnglish)
            return
        }
        guard let page = document.page(at: pageIndex) else { return }

        // Bu OCR isteğini etiketle: kullanıcı durdurur/sayfa değişirse eski sonuç yok sayılır
        speechGeneration += 1
        let generation = speechGeneration
        isPreparingSpeech = true

        Task.detached(priority: .userInitiated) {
            let text = await OCRService.recognizeText(on: page)
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            await MainActor.run {
                guard generation == self.speechGeneration else { return }
                self.isPreparingSpeech = false
                if trimmed.isEmpty {
                    self.handleEmptyPage(at: pageIndex, document: document, isEnglish: isEnglish)
                } else {
                    self.ocrSpeechCache[pageIndex] = trimmed
                    self.speakResolved(trimmed, at: pageIndex, document: document, isEnglish: isEnglish)
                }
            }
        }
    }

    /// OCR dahil hiçbir kaynaktan metin gelmediyse: durum mesajı ya da sayfayı atla
    private func handleEmptyPage(at pageIndex: Int, document: PDFDocument, isEnglish: Bool) {
        if isContinuousReading {
            if pageIndex + 1 < document.pageCount {
                if let nextPage = document.page(at: pageIndex + 1) {
                    speechDrivenPage = pageIndex + 1
                    pdfView?.go(to: nextPage)
                    currentPage = pageIndex + 1
                    speakPage(at: pageIndex + 1)
                }
            } else {
                isContinuousReading = false
                errorMessage = isEnglish
                    ? "Finished reading all pages."
                    : "Tüm sayfalar okundu."
            }
        } else {
            errorMessage = isEnglish
                ? "No readable text found on this page."
                : "Bu sayfada okunacak metin bulunamadı."
        }
    }

    /// Metin hazır (doğrudan PDF'ten ya da OCR'dan) → seslendir ve bitince devam et
    private func speakResolved(_ text: String, at pageIndex: Int, document: PDFDocument, isEnglish: Bool) {
        // Bu okuma oturumunu etiketle: sayfa değişince eski geri çağrılar yok sayılır
        speechGeneration += 1
        let generation = speechGeneration
        speechRestartTask?.cancel()

        DispatchQueue.main.async {
            guard generation == self.speechGeneration else { return }
            if let page = document.page(at: pageIndex) {
                self.speechDrivenPage = pageIndex
                pdfView?.go(to: page)
            }
            currentPage = pageIndex
        }

        // Metni hafızaya al → vurgula için kullanılır
        spokenText = text
        speakingPageIndex = pageIndex

        // Türkçe diksiyon: sayılar, yüzdeler, semboller ve kısaltmalar açılır;
        // kelime konumları orijinal sayfa metnine geri eşlenir (sarı vurgu kaymaz)
        let normalized = prepareForSpeech(text)

        SpeechService.shared.speak(normalized.text, completion: { [self] range in
            let original = range.flatMap { normalized.originalRange(for: $0) } ?? range
            // Ses geri çağrısında yalnızca state güncelle; PDF vurgusu
            // .onChange ile ana iş parçacığında uygulanır (ses akışını bloklamaz)
            DispatchQueue.main.async {
                guard generation == self.speechGeneration else { return }
                currentHighlightedRange = original
            }
        }, onFinish: { [self] in
            DispatchQueue.main.async {
                guard generation == self.speechGeneration else { return }
                clearSpokenHighlight()
                if isContinuousReading {
                    let nextPage = pageIndex + 1
                    if nextPage < document.pageCount {
                        speakPage(at: nextPage)
                    } else {
                        isContinuousReading = false
                        errorMessage = isEnglish
                            ? "Finished reading all pages."
                            : "Tüm sayfalar okundu."
                    }
                }
            }
        })
    }

    /// Seslendirilen kelimeyi PDF sayfası üzerinde sarı arka planla vurgular.
    /// Taranmış (metin katmanı olmayan) sayfalarda seçilebilir metin olmadığı için
    /// vurgu uygulanmaz; seslendirme normal devam eder.
    private func updatePDFHighlight(_ range: NSRange?) {
        guard let pdfView else { return }
        guard let range,
              let document,
              let pageIndex = speakingPageIndex,
              let page = document.page(at: pageIndex),
              let pageText = page.string,
              range.location >= 0,
              range.upperBound <= (pageText as NSString).length,
              let selection = page.selection(for: range) else {
            pdfView.highlightedSelections = nil
            return
        }
        selection.color = UIColor.yellow.withAlphaComponent(0.45)
        pdfView.highlightedSelections = [selection]
    }

    private func clearSpokenHighlight() {
        currentHighlightedRange = nil
        speakingPageIndex = nil
        pdfView?.highlightedSelections = nil
    }

    private func stopSpeaking() {
        isContinuousReading = false
        speechRestartTask?.cancel()
        // Bekleyen OCR'ı ve eski ses geri çağrılarını iptal et
        speechGeneration += 1
        speechDrivenPage = nil
        isPreparingSpeech = false
        clearSpokenHighlight()
        SpeechService.shared.stop()
    }

    /// Kullanıcı kaydırma / alt gezinme / "Sayfaya Git" / arama / küçük resim
    /// ile sayfa değiştirdiğinde: eski sayfanın sesini anında kes.
    /// Yeni sayfa "Seslendir" butonuyla veya "Bölüm/Aç" menüsüyle
    /// kullanıcı istediği anda başlatılır — böylece eski sesle yarışı yok.
    private func handleUserPageChange(to pageIndex: Int) {
        speechDrivenPage = nil
        // Sadece sesi kes; otomatik tekrar başlatma yapma (kullanıcı karar verir)
        stopSpeaking()
        // isContinuousReading'i false tut → kullanıcı "Seslendir" bastığında
        // speakCurrentPage() ile yeni sayfadan başlayacak
    }

    private func thumbnailStrip(document: PDFDocument) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(0..<document.pageCount, id: \.self) { index in
                    if let page = document.page(at: index) {
                        Button {
                            jump(to: index)
                        } label: {
                            VStack(spacing: 2) {
                                Image(uiImage: page.thumbnail(of: CGSize(width: 48, height: 64), for: .mediaBox))
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 48, height: 64)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4)
                                            .stroke(currentPage == index ? Color.accentColor : Color.clear, lineWidth: 2)
                                    )
                                Text("\(index + 1)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .frame(height: 100)
        .background(.bar)
    }
}

// MARK: - TopBarButton Model
struct TopBarButton: Identifiable {
    let id: String
    let icon: String
    let label: String
    let action: () -> Void
}

// MARK: - Paylaşım Sayfası (AirDrop, Dosyalar, Mesajlar vb.)
private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
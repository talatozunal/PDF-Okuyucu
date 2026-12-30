import SwiftUI
import PDFKit

struct BookmarksView: View {
    let document: PDFDocument
    let documentName: String
    let onSelectPage: (Int) -> Void
    // Opsiyonel: bölümden doğrudan dinlemeye başla
    var onListenPage: ((Int) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var pages: [Int] = []
    @State private var mode: Mode
    @State private var chapters: [PDFChapter] = []
    @State private var isDetecting = false

    init(
        document: PDFDocument,
        documentName: String,
        onSelectPage: @escaping (Int) -> Void,
        onListenPage: ((Int) -> Void)? = nil,
        initialMode: Mode = .bookmarks
    ) {
        self.document = document
        self.documentName = documentName
        self.onSelectPage = onSelectPage
        self.onListenPage = onListenPage
        _mode = State(initialValue: initialMode)
    }

    enum Mode: String, CaseIterable, Identifiable {
        case bookmarks = "Yer İmleri"
        case chapters = "Bölümler"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Görünüm", selection: $mode) {
                    ForEach(Mode.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 10)

                if mode == .bookmarks {
                    bookmarksList
                } else {
                    chaptersList
                }
            }
            .navigationTitle(mode == .bookmarks ? "Yer İmleri" : "Bölümler")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear {
                pages = BookmarkStore.shared.bookmarks(for: documentName)
                detectChapters()
            }
            .onChange(of: mode) { newValue in
                if newValue == .chapters {
                    detectChapters()
                }
            }
        }
    }

    // MARK: - Yer İmleri

    private var bookmarksList: some View {
        Group {
            if pages.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "star")
                        .font(.system(size: 44))
                        .foregroundStyle(.secondary)
                    Text("Henüz yer imi yok.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(pages, id: \.self) { pageIndex in
                        Button {
                            onSelectPage(pageIndex)
                        } label: {
                            HStack {
                                Text("Sayfa \(pageIndex + 1)")
                                Spacer()
                                Image(systemName: "star.fill")
                                    .foregroundStyle(.yellow)
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                BookmarkStore.shared.toggle(page: pageIndex, documentName: documentName)
                                pages = BookmarkStore.shared.bookmarks(for: documentName)
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Bölümler (sesli kitap görünümü)

    private var chaptersList: some View {
        Group {
            if isDetecting {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Bölümler taranıyor...")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if chapters.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "list.bullet.rectangle")
                        .font(.system(size: 44))
                        .foregroundStyle(.secondary)
                    Text("Bu belgede bölüm başlığı bulunamadı.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(chapters) { chapter in
                    HStack(spacing: 12) {
                        Button {
                            onSelectPage(chapter.page)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(chapter.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text("Sayfa \(chapter.page + 1)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        if let onListenPage {
                            Button {
                                onListenPage(chapter.page)
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .foregroundStyle(.tint)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Bu bölümden dinlemeye başla")
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - Bölüm algılama (arka planda)

    private func detectChapters() {
        guard chapters.isEmpty, !isDetecting else { return }
        // Kitap listesinde zaten tarandıysa (ChapterLibrary önbelleği) tekrar tarama
        if let cached = ChapterLibrary.shared.chapters(forName: documentName), !cached.isEmpty {
            chapters = cached
            return
        }
        isDetecting = true
        let doc = document
        Task.detached(priority: .userInitiated) {
            let result = ChapterDetector.detect(in: doc)
            await MainActor.run {
                chapters = result
                isDetecting = false
            }
        }
    }
}

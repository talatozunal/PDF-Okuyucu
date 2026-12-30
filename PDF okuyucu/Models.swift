import Foundation
import UIKit
import PDFKit
import Combine

struct RecentDocument: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var bookmarkData: Data
    var lastOpened: Date
    var folder: String?
    var lastPage: Int?

    init(id: UUID = UUID(), name: String, bookmarkData: Data, lastOpened: Date = Date(), folder: String? = nil, lastPage: Int? = nil) {
        self.id = id
        self.name = name
        self.bookmarkData = bookmarkData
        self.lastOpened = lastOpened
        self.folder = folder
        self.lastPage = lastPage
    }
}

// MARK: - Sesli Kitap: Bölüm modeli

struct PDFChapter: Identifiable, Hashable, Codable {
    let id: Int
    let title: String
    let page: Int // 0 tabanlı sayfa indeksi
}

// MARK: - Bölüm Algılama
// PDF'i otomatik olarak sesli kitaba çevirmenin ilk adımı: başlıkları bulmak.
enum ChapterDetector {

    // "BÖLÜM 3", "CHAPTER 2", "PARÇA I", "1. BÖLÜM" gibi açık ibareler
    private static let explicitRegex = try! NSRegularExpression(
        pattern: #"^(?:\d{1,3}[.)]\s+)?(?:BÖLÜM|BOLUM|CHAPTER|PART|PARÇA|PARCA|ÜNİTE|UNITE|CİLT|CILT|KİTAP|KITAP)\s+(?:\d{1,3}|[IVXLC]+)\b"#
    )

    // "1. Giriş", "3) Metabolizma" gibi numaralı başlıklar
    private static let numberedRegex = try! NSRegularExpression(
        pattern: #"^\d{1,3}[.)]\s+\S"#
    )

    /// Belgede bölüm başlıklarını bulur. İzlenen kurallar:
    /// 1. Açık bölüm ibareleri (yukarıdaki regex) — font boyutu aranmaz.
    /// 2. Bağımsız (öncesi ve sonrası boş satır) BÜYÜK HARF başlıklar: "GİRİŞ"
    /// 3. Bağımsız numaralı başlıklar: "1. Giriş"
    /// Kurallar 2-3'te başlık fontunun gövde fontundan biraz büyük olması gerekir.
    /// Aynı başlık tekrar ediyorsa (sayfa üstbilgisi gibi) yalnızca ilk görülüğü alınır.
    static func detect(in document: PDFDocument) -> [PDFChapter] {
        var chapters: [PDFChapter] = []
        var seenTitles = Set<String>()

        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }
            guard let attributed = page.attributedString else { continue }
            let nsText = attributed.string as NSString
            let fullLength = nsText.length
            guard fullLength > 0 else { continue }

            let bodySize = dominantFontSize(in: attributed)
            let lines = lineRanges(in: nsText, length: fullLength)
            var consumedIndexes = Set<Int>()

            for (index, line) in lines.enumerated() {
                let trimmed = line.text.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { continue }
                // Bir önceki başlığa birleştirilmiş satırı tekrar bölüme çevirme
                guard !consumedIndexes.contains(index) else { continue }

                let upper = trimmed.uppercased(with: Locale(identifier: "tr_TR"))
                let isExplicit = matchesExplicit(upper)
                let prevBlank = index == 0 || lines[index - 1].text.trimmingCharacters(in: .whitespaces).isEmpty
                let nextBlank = index == lines.count - 1 || lines[index + 1].text.trimmingCharacters(in: .whitespaces).isEmpty

                // PDF'lerde "boş satır" çoğu zaman metinde \n\n olarak görünmez,
                // yalnızca dikey boşluktur. Bu yüzden iki sinyal kullanıyoruz:
                // - Bağımsızlık (öncesi ve sonrası boş satır)
                // - Gövdeden belirgin şekilde büyük font (≥ %20 veya +2 pt)
                let lineSize = fontSize(at: line.location, in: attributed)
                let muchBigger = bodySize > 0 && (lineSize >= bodySize * 1.2 || lineSize >= bodySize + 2)
                let standalone = prevBlank && nextBlank

                var isHeading = isExplicit

                if !isHeading {
                    // Roma rakamları kısa olabilir: I, II, IV, IX, XVIII ...
                    let isRoman = upper.range(of: #"^[IVXLCDM]{1,8}$"#, options: .regularExpression) != nil
                    let lengthOK = isRoman || (trimmed.count >= 3 && trimmed.count <= 70)
                    let lastChar = trimmed.suffix(1)
                    let noSentenceEnd = "." != lastChar && "," != lastChar && ";" != lastChar
                        && ":" != lastChar && "?" != lastChar && "!" != lastChar
                    let hasLetters = trimmed.rangeOfCharacter(from: .letters) != nil
                    let isAllCaps = hasLetters && upper == trimmed
                    let isNumbered = numberedRegex.firstMatch(
                        in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)
                    ) != nil

                    // 2. Büyük harf başlık: bağımsız ya da fontu belirgin şekilde büyük
                    if lengthOK && noSentenceEnd && isAllCaps && (standalone || muchBigger) {
                        isHeading = true
                    }
                    // 3. Numaralı başlık: bağımsız ya da fontu belirgin şekilde büyük
                    else if lengthOK && isNumbered && (standalone || muchBigger) {
                        isHeading = true
                    }
                }

                guard isHeading else { continue }

                var title = trimmed.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)

                // "BÖLÜM 3" tek başına duruyorsa altındaki başlığı da başlığa ekle
                if isExplicit && title.count <= 14, index + 1 < lines.count {
                    let next = lines[index + 1].text.trimmingCharacters(in: .whitespaces)
                    if !next.isEmpty && next.count <= 60 {
                        title += " — " + next
                        consumedIndexes.insert(index + 1) // o satır artık ayrı bölüm olmasın
                    }
                }

                // Aynı başlık tekrar ediyorsa (üstbilgi) atla
                guard seenTitles.insert(upper).inserted else { continue }

                chapters.append(PDFChapter(id: chapters.count, title: title, page: pageIndex))
            }

            if chapters.count >= 500 { break }
        }
        return chapters
    }

    // MARK: - Yardımcılar

    private static func matchesExplicit(_ upper: String) -> Bool {
        explicitRegex.firstMatch(in: upper, range: NSRange(upper.startIndex..., in: upper)) != nil
    }

    private struct Line {
        let location: Int
        let text: String
    }

    /// Metni satır satır böler (\r\n ve \r da dahil)
    private static func lineRanges(in nsText: NSString, length: Int) -> [Line] {
        var lines: [Line] = []
        var start = 0
        while start < length {
            var end = start
            while end < length {
                let ch = nsText.character(at: end)
                if ch == 10 || ch == 13 { break }
                end += 1
            }
            lines.append(Line(location: start, text: nsText.substring(with: NSRange(location: start, length: end - start))))
            if end >= length { break }
            let ch = nsText.character(at: end)
            if ch == 13 && end + 1 < length && nsText.character(at: end + 1) == 10 {
                start = end + 2
            } else {
                start = end + 1
            }
        }
        return lines
    }

    /// Sayfadaki gövde fontu boyutunu tahmin et (örneklemelerin en sık olanı)
    private static func dominantFontSize(in text: NSAttributedString) -> CGFloat {
        let length = text.length
        guard length > 0 else { return 0 }
        var locations = [0]
        if length > 8 {
            locations = [0, length / 4, length / 2, (length * 3) / 4, length - 1]
        }
        var counts: [CGFloat: Int] = [:]
        let fullRange = NSRange(location: 0, length: length)
        for location in locations where location < length {
            var effective = NSRange(location: 0, length: 0)
            guard let font = text.attribute(
                .font, at: location, longestEffectiveRange: &effective, in: fullRange
            ) as? UIFont else { continue }
            counts[font.pointSize, default: 0] += 1
        }
        return counts.max(by: { $0.value < $1.value })?.key ?? 0
    }

    private static func fontSize(at location: Int, in text: NSAttributedString) -> CGFloat {
        guard location < text.length,
              let font = text.attribute(.font, at: location, effectiveRange: nil) as? UIFont
        else { return 0 }
        return font.pointSize
    }
}

// MARK: - Bölüm Kütüphanesi (önbellek + arka plan algılama)
// Kitap listesinde "N bölüm" rozetini göstermek ve bölümlü okumayı
// mümkün kılmak için her kitabın bölümlerini bir kez tarar, sonuçları
// kalıcı olarak saklar (yeniden açılınca anında hazır olsun diye).
final class ChapterLibrary: ObservableObject {
    static let shared = ChapterLibrary()

    @Published private(set) var chaptersByName: [String: [PDFChapter]] = [:]
    private var inProgress = Set<String>()
    private let queue = DispatchQueue(label: "pdf.chapter.detect", qos: .utility)
    private let storageKey = "pdfReader.chapterCache"

    private init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let cached = try? JSONDecoder().decode([String: [PDFChapter]].self, from: data) {
            chaptersByName = cached
        }
    }

    /// Kitabın bölümleri; nil = henüz taranmadı, [] = bölüm bulunamadı
    func chapters(forName name: String) -> [PDFChapter]? {
        chaptersByName[name]
    }

    /// Arka planda (seri kuyrukta) bölümleri tarar; sonuç ana thread'de yayımlanır
    func ensureChapters(for url: URL) {
        let name = url.lastPathComponent
        guard chaptersByName[name] == nil, !inProgress.contains(name) else { return }
        inProgress.insert(name)
        queue.async { [weak self] in
            let result = PDFDocument(url: url).map { ChapterDetector.detect(in: $0) } ?? []
            DispatchQueue.main.async {
                guard let self else { return }
                self.inProgress.remove(name)
                self.chaptersByName[name] = result
                self.persist()
            }
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(chaptersByName) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}

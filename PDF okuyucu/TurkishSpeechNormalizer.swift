import Foundation

/// Normalleştirilmiş seslendirme metni + orijinal metne geri eşleme tablosu.
/// AVSpeechSynthesizer kelime konumunu normalleştirilmiş metin üzerinde bildirir;
/// bu tablo saydaki sarı vurgunun doğru kelimeye oturmasını sağlar.
struct NormalizedSpeechText {
    let text: String
    /// Normalleştirilmiş UTF-16 birim indisi -> orijinal UTF-16 birim indisi
    let mapToOriginal: [Int]

    func originalRange(for range: NSRange) -> NSRange? {
        guard !mapToOriginal.isEmpty else { return nil }
        let upper = mapToOriginal.count
        let start = min(max(range.location, 0), upper - 1)
        let end = min(max(range.upperBound - 1, start), upper - 1)
        let origStart = mapToOriginal[start]
        let origEnd = max(mapToOriginal[end], origStart)
        return NSRange(location: origStart, length: origEnd - origStart + 1)
    }
}

/// Türkçe diksiyon kurallarına göre seslendirme metnini hazırlar.
/// - Sayılar, ondalıklar, yüzdeler ve sıra sayıları konuşma diline çevrilir
/// - Semboller (& % € ° + = …) ve yaygın kısaltmalar (Dr., İng., vs.) açılır
/// - Orijinal metinle birebir eşleme korunduğu için PDF üzerindeki sarı vurgu kaymaz
enum TurkishSpeechNormalizer {
    private static let trLocale = Locale(identifier: "tr_TR")

    private static let ones = ["", "bir", "iki", "üç", "dört", "beş", "altı", "yedi", "sekiz", "dokuz"]
    private static let tens = ["", "on", "yirmi", "otuz", "kırk", "elli", "altmış", "yetmiş", "seksen", "doksan"]

    private static let ordinals1To20 = [
        "", "birinci", "ikinci", "üçüncü", "dördüncü", "beşinci", "altıncı", "yedinci",
        "sekizinci", "dokuzuncu", "onuncu", "on birinci", "on ikinci", "on üçüncü",
        "on dördüncü", "on beşinci", "on altıncı", "on yedinci", "on sekizinci", "on dokuzuncu", "yirminci"
    ]
    private static let tensOrdinals: [Int: String] = [
        20: "yirminci", 30: "otuzuncu", 40: "kırkıncı", 50: "ellinci",
        60: "altmışıncı", 70: "yetmişinci", 80: "sekseninci", 90: "doksanıncı"
    ]

    /// Sıra sayısından sonra geldiğinde "19. yüzyıl" -> "ondokuzuncu yüzyıl" yapılacak sözcükler
    private static let ordinalFollowers: Set<String> = [
        "yüzyıl", "yıl", "bölüm", "sayfa", "kısım", "cilt", "sıra", "baskı",
        "cümle", "satır", "paragraf", "madde", "hafta", "ay", "gün", "saat",
        "dakika", "saniye", "basamak", "numara", "no"
    ]

    private static let symbolWords: [UInt16: String] = [
        38: " ve ",        // &
        37: " yüzde ",     // %
        0x20AC: " avro ",  // €
        36: " dolar ",     // $
        163: " sterlin ",  // £
        176: " derece ",   // °
        43: " artı ",      // +
        61: " eşittir ",   // =
        64: " at ",        // @
        215: " çarpı ",    // ×
        247: " bölü ",     // ÷
        167: " paragraf ", // §
        8776: " yaklaşık ",// ≈
        8800: " eşit değildir " // ≠
    ]

    /// Küçük harf, noktalı Türkçe anahtarlar; yalnızca kelime başında eşleşir
    private static let abbreviations: [(String, String)] = [
        ("prof.", "Profesör"), ("doç.", "Doçent"), ("yrd.", "Yardımcı"),
        ("dr.", "Doktor"), ("av.", "Avukat"), ("mim.", "Mimar"),
        ("ing.", "İngilizce"), ("türk.", "Türkçe"), ("fr.", "Fransızca"),
        ("alm.", "Almanca"), ("vs.", "vesaire"), ("vb.", "ve benzeri"),
        ("bkz.", "bakınız"), ("no.", "Numara"), ("ss.", "sayfalar"),
        ("s.", "Sayfa"), ("ç.", "çeviren"), ("c.", "Cilt")
    ]

    static func normalize(_ input: String) -> NormalizedSpeechText {
        let ns = input as NSString
        let length = ns.length
        guard length > 0 else { return NormalizedSpeechText(text: input, mapToOriginal: []) }

        var output = ""
        var map: [Int] = []
        map.reserveCapacity(length + length / 4)

        /// Metin parçasını ekler ve her UTF-16 birimini orijinal aralığa eşler
        func append(_ piece: String, from origStart: Int, to origEnd: Int) {
            let pieceNS = piece as NSString
            let n = pieceNS.length
            guard n > 0 else { return }
            output += piece
            let span = max(origEnd - origStart, 0)
            for j in 0..<n {
                let mapped = span == 0 ? origStart : origStart + (j * span) / n
                map.append(min(mapped, max(origStart, length - 1)))
            }
        }

        /// Orijinal metni birebir kopyalar (surrogate çiftleri dahil)
        func appendRaw(from start: Int, count: Int) {
            let chunk = ns.substring(with: NSRange(location: start, length: count))
            output += chunk
            for _ in 0..<count { map.append(start) }
        }

        func isDigit(_ ch: UInt16) -> Bool { ch >= 48 && ch <= 57 }
        func isLetter(_ ch: UInt16) -> Bool {
            (ch >= 65 && ch <= 90) || (ch >= 97 && ch <= 122) ||
            (ch >= 192 && ch <= 255) || ch == 0x0130 || ch == 0x0131 ||
            ch == 0x015E || ch == 0x015F || ch == 0x011E || ch == 0x011F
        }
        func isWordBoundary(_ index: Int) -> Bool {
            index == 0 || (!isLetter(ns.character(at: index - 1)) && !isDigit(ns.character(at: index - 1)))
        }
        func readDigits(from start: Int) -> Int {
            var j = start
            while j < length && isDigit(ns.character(at: j)) { j += 1 }
            return j
        }
        func readWordEnd(from start: Int) -> Int {
            var j = start
            while j < length && isLetter(ns.character(at: j)) { j += 1 }
            return j
        }

        var i = 0
        while i < length {
            let ch = ns.character(at: i)

            // 1) Rakamlar: binlik ayırıcı, ondalık, yüzde, sıra sayısı veya normal sayı
            if isDigit(ch) {
                let numEnd = readDigits(from: i)
                var num = ns.substring(with: NSRange(location: i, length: numEnd - i))

                // "1.250.000" → binlik ayırıcı; "3.14" / "3,14" → ondalık
                if numEnd < length, ns.character(at: numEnd) == 46 || ns.character(at: numEnd) == 44 {
                    let sep = ns.character(at: numEnd)
                    let fracStart = numEnd + 1
                    if fracStart < length, isDigit(ns.character(at: fracStart)) {
                        let fracEnd = readDigits(from: fracStart)
                        let isThousands = sep == 46 && (fracEnd - fracStart == 3)
                        if isThousands {
                            var end = fracEnd
                            num += ns.substring(with: NSRange(location: fracStart, length: fracEnd - fracStart))
                            // Art arda 3'lü grupları topla
                            while end < length, ns.character(at: end) == 46 {
                                let next = end + 1
                                let nextEnd = readDigits(from: next)
                                guard nextEnd > next, nextEnd - next == 3 else { break }
                                num += ns.substring(with: NSRange(location: next, length: nextEnd - next))
                                end = nextEnd
                            }
                            // Binlikten sonra virgülle ondalık: "1.250,50"
                            if end < length, ns.character(at: end) == 44 {
                                let decStart = end + 1
                                if decStart < length, isDigit(ns.character(at: decStart)) {
                                    let decEnd = readDigits(from: decStart)
                                    let frac = ns.substring(with: NSRange(location: decStart, length: decEnd - decStart))
                                    append("\(numberWords(num)) nokta \(numberWords(frac))", from: i, to: decEnd)
                                    i = decEnd
                                    continue
                                }
                            }
                            append(numberWords(num), from: i, to: end)
                            i = end
                            continue
                        } else {
                            let frac = ns.substring(with: NSRange(location: fracStart, length: fracEnd - fracStart))
                            append("\(numberWords(num)) nokta \(numberWords(frac))", from: i, to: fracEnd)
                            i = fracEnd
                            continue
                        }
                    }
                }

                // "20%" -> "yüzde yirmi"
                if numEnd < length && ns.character(at: numEnd) == 37 {
                    append("yüzde \(numberWords(num))", from: i, to: numEnd + 1)
                    i = numEnd + 1
                    continue
                }

                // "19. yüzyıl" -> "ondokuzuncu yüzyıl"
                if numEnd < length && ns.character(at: numEnd) == 46 {
                    let afterDot = numEnd + 1
                    if afterDot < length {
                        let next = ns.character(at: afterDot)
                        if next == 32 || next == 0x00A0 || next == 0x000A {
                            let wEnd = readWordEnd(from: afterDot + 1)
                            if wEnd > afterDot + 1 {
                                let word = ns.substring(with: NSRange(location: afterDot + 1, length: wEnd - (afterDot + 1)))
                                    .lowercased(with: trLocale)
                                // "yüzyıl" / "yüzyılda" / "sayfada" gibi çekimli halleri de yakala
                                if ordinalFollowers.contains(where: { word.hasPrefix($0) }) {
                                    append(ordinalWords(num), from: i, to: numEnd + 1)
                                    i = numEnd + 1
                                    continue
                                }
                            }
                        }
                    }
                }

                append(numberWords(num), from: i, to: numEnd)
                i = numEnd
                continue
            }

            // 2) Kısaltmalar (yalnızca kelime başında)
            if isWordBoundary(i) {
                var matched = false
                for (key, value) in abbreviations {
                    let keyNS = key as NSString
                    if i + keyNS.length <= length,
                       ns.substring(with: NSRange(location: i, length: keyNS.length))
                        .lowercased(with: trLocale) == key {
                        append(value, from: i, to: i + keyNS.length)
                        i += keyNS.length
                        matched = true
                        break
                    }
                }
                if matched { continue }
            }

            // 3) Semboller (boşlukları yalnızca gerektiğinde ekle)
            if let replacement = symbolWords[ch] {
                let opening: Set<Character> = ["(", "[", "{", "“", "\"", "'"]
                let closing: Set<Character> = [",", ".", ";", ":", "!", "?", ")", "]", "}", "”", "\"", "'"]
                let last = output.last
                let needsLeading = last != nil && !last!.isWhitespace && !opening.contains(last!)
                var needsTrailing = true
                if i + 1 < length {
                    let nextScalar = UnicodeScalar(ns.character(at: i + 1))
                    if let nextScalar {
                        let next = Character(nextScalar)
                        needsTrailing = !next.isWhitespace && !closing.contains(next)
                    }
                }
                let core = replacement.trimmingCharacters(in: .whitespaces)
                append("\(needsLeading ? " " : "")\(core)\(needsTrailing ? " " : "")", from: i, to: i + 1)
                i += 1
                continue
            }

            // 4) PDF görsel satır kırılımlarını boşluğa çevir: satır sonunda duraksama olmasın
            if ch == 0x000A || ch == 0x000D {
                append(" ", from: i, to: i + 1)
                i += 1
                continue
            }

            // 5) Birebir kopya (UTF-16 surrogate çiftleri dahil)
            let unitCount: Int = (ch >= 0xD800 && ch <= 0xDBFF && i + 1 < length) ? 2 : 1
            appendRaw(from: i, count: unitCount)
            i += unitCount
        }

        return NormalizedSpeechText(text: output, mapToOriginal: map)
    }

    // MARK: - Sayı -> Türkçe sözcük

    private static func numberWords(_ digits: String) -> String {
        // "05", "07" gibi baştaki sıfırlar rakam rakam okunur (saat/tarih için doğal)
        if digits.count > 1 && digits.hasPrefix("0") {
            return digits.map { ones[Int(String($0)) ?? 0] }.joined(separator: " ")
        }
        guard let value = Int64(digits) else {
            return digits.map { ones[Int(String($0)) ?? 0] }.joined(separator: " ")
        }
        return numberWords(value)
    }

    private static func numberWords(_ value: Int64) -> String {
        if value == 0 { return "sıfır" }
        var parts: [String] = []

        let billion = value / 1_000_000_000
        let million = (value / 1_000_000) % 1000
        let thousand = (value / 1000) % 1000
        let rest = value % 1000

        if billion > 0 { parts.append(contentsOf: [underThousand(Int(billion)), "milyar"]) }
        if million > 0 { parts.append(contentsOf: [underThousand(Int(million)), "milyon"]) }
        if thousand > 0 {
            if thousand != 1 { parts.append(underThousand(Int(thousand))) }
            parts.append("bin")
        }
        if rest > 0 { parts.append(underThousand(Int(rest))) }
        return parts.joined(separator: " ")
    }

    private static func underThousand(_ n: Int) -> String {
        var parts: [String] = []
        let h = n / 100
        if h > 0 {
            if h > 1 { parts.append(ones[h]) }
            parts.append("yüz")
        }
        let rem = n % 100
        if rem > 0 {
            let t = rem / 10
            let o = rem % 10
            if t > 0 { parts.append(tens[t]) }
            if o > 0 { parts.append(ones[o]) }
        }
        return parts.joined(separator: " ")
    }

    private static func ordinalWords(_ digits: String) -> String {
        guard let n = Int(digits), n >= 1 else { return numberWords(digits) }
        if n <= 20 { return ordinals1To20[n] }
        if n < 100 {
            let t = n / 10
            let o = n % 10
            if o == 0 { return tensOrdinals[t] ?? "\(tens[t])üncü" }
            return "\(tens[t]) \(ordinals1To20[o])"
        }
        // 100 ve üzeri için genel ek: "iki yüzüncü" yerine "iki yüz inci" (anlaşılır)
        return "\(numberWords(Int64(n))) inci"
    }
}

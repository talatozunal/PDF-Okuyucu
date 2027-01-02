import AVFoundation

final class SpeechService: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = SpeechService()

    private let synthesizer = AVSpeechSynthesizer()
    var isSpeaking: Bool { synthesizer.isSpeaking || synthesizer.isPaused }
    private var highlightHandler: ((NSRange?) -> Void)?
    private var finishHandler: (() -> Void)?

    // Parçalı okuma: her parçanın orijinal metindeki UTF-16 başlangıç konumu
    // (kelime vurgusu için gerekli)
    private var segmentOffsets: [ObjectIdentifier: Int] = [:]
    private var remainingSegments = 0

    private struct SpeechSegment {
        let text: String
        let offset: Int
        let pauseAfter: TimeInterval
    }

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, completion: ((NSRange?) -> Void)? = nil, onFinish: (() -> Void)? = nil) {
        // Önce eski oturumun durumunu temizle, sonra durdur — böylece durdurma
        // sırasında gelen senkron didFinish/didCancel sinyalleri yok sayılır.
        segmentOffsets.removeAll()
        remainingSegments = 0
        highlightHandler = nil
        finishHandler = nil

        synthesizer.stopSpeaking(at: .immediate)

        // Kullanıcı tercihine göre ses oturumu kategorisi seçilir.
        // Varsayılan .playback: YouTube/müzik uygulamaları gibi sessiz modda
        // (Ring/Silent switch kapalıyken) ve arka planda ses çalmaya devam eder.
        // .ambient seçilirse cihazın sessiz anahtarı sesi keser.
        let enableBackground = UserDefaults.standard.object(forKey: "enableBackgroundSpeech") as? Bool ?? true
        let audioCategory: AVAudioSession.Category = enableBackground ? .playback : .ambient
        let audioMode: AVAudioSession.Mode = enableBackground ? .spokenAudio : .default
        do {
            try AVAudioSession.sharedInstance().setCategory(audioCategory, mode: audioMode, options: .duckOthers)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Ses oturumu başlatılamadı: \(error.localizedDescription)")
        }

        // Kelime takibi (vurgulama) geri çağrısını bağla
        self.highlightHandler = completion
        self.finishHandler = onFinish

        // Noktalama işaretlerine göre parçala: "." → tam durma, "," → yarım durma
        let segments = splitForSpeech(text)
        guard !segments.isEmpty else {
            let handler = finishHandler
            finishHandler = nil
            highlightHandler = nil
            handler?()
            return
        }

        let voice = resolveVoice(for: text)
        let rate = resolveRate()

        remainingSegments = segments.count
        for segment in segments {
            let utterance = AVSpeechUtterance(string: segment.text)
            utterance.voice = voice
            utterance.rate = rate
            // Parça bitişinde uygulanacak duraklama (sıradaki parça öncesi)
            utterance.postUtteranceDelay = segment.pauseAfter
            segmentOffsets[ObjectIdentifier(utterance)] = segment.offset
            synthesizer.speak(utterance) // kuyruğa sırayla ekler
        }
    }

    func stop() {
        // Önce durumu temizle, sonra durdur (senkron sinyaller yok sayılsın)
        segmentOffsets.removeAll()
        remainingSegments = 0
        highlightHandler?(nil)
        highlightHandler = nil
        finishHandler = nil

        // Kuyrukta parça veya parçalar arası bekleme varsa da durdur
        synthesizer.stopSpeaking(at: .immediate)
    }

    // MARK: - Ses ve hız seçimi

    private func resolveVoice(for text: String) -> AVSpeechSynthesisVoice? {
        // Okuma dili: arayüz dili + metin dili tahmini
        let langCode = shouldReadAsTurkish(text) ? "tr-TR" : "en-US"
        let wantedPrefix = String(langCode.prefix(2)) // "tr" veya "en"

        var chosenVoice: AVSpeechSynthesisVoice?

        // 1. Kullanıcının seçtiği özel sesi kullan — ama yalnızca okuma diliyle uyumluysa.
        //    (Uyumlu değilse Türkçe metni İngilizce sesle okur: "sıkıntı" → "sikinti")
        if let savedID = preferredVoiceIdentifier(),
           let customVoice = AVSpeechSynthesisVoice(identifier: savedID),
           customVoice.language.hasPrefix(wantedPrefix) {
            chosenVoice = customVoice
        }

        // 2. Uyumlu özel ses yoksa sistemin o dil için önerdiği sesi al (tr-TR / en-US)
        if chosenVoice == nil {
            chosenVoice = AVSpeechSynthesisVoice(language: langCode)
        }

        // 3. O dilde hiç ses yoksa (ör. Türkçe ses indirilmemişse) cihazda yüklü
        //    en iyi tr/en sesini bul
        if chosenVoice == nil {
            let candidates = AVSpeechSynthesisVoice.speechVoices().filter { voice in
                guard voice.language.hasPrefix(wantedPrefix) else { return false }
                if #available(iOS 17.0, *) {
                    if voice.voiceTraits.contains(.isPersonalVoice) { return false }
                }
                return true
            }
            chosenVoice = candidates.max { qualityRank($0) < qualityRank($1) }
        }

        if chosenVoice == nil {
            print("Uyarı: \(langCode) için sesli okuma sesi bulunamadı. Ayarlar > Erişilebilirlik > Konuşma İçeriği > Sesler yolundan indirin.")
        }

        return chosenVoice
    }

    private func qualityRank(_ voice: AVSpeechSynthesisVoice) -> Int {
        switch voice.quality {
        case .premium: return 3
        case .enhanced: return 2
        default: return 1
        }
    }

    private func resolveRate() -> Float {
        let multiplier = UserDefaults.standard.object(forKey: "speechRateMultiplier") as? Double ?? 0.8
        let scaledRate = AVSpeechUtteranceDefaultSpeechRate * Float(multiplier)
        return min(max(scaledRate, AVSpeechUtteranceMinimumSpeechRate),
                   AVSpeechUtteranceMaximumSpeechRate)
    }

    // MARK: - Belge bazlı okuma dili

    /// Açık belge için kilitlenen okuma dili ("tr" / "en").
    /// Sayfa sayfa dil tahmini yapılmaz: İngilizce bir kitapta tek bir Türkçe
    /// cümle geçse bile sesin Yelda'ya dönmesi engellenir.
    private var lockedReadingLanguage: String?
    var readingLanguage: String? { lockedReadingLanguage }

    /// Açık belgenin dosya adı: ses tercihi belgeye özel saklanır,
    /// önceki kitabın seçtiği ses sonrakine aktarılmaz.
    private var currentDocumentName: String?

    func setReadingLanguage(_ language: String?) {
        lockedReadingLanguage = language
    }

    func setDocument(_ name: String?) {
        currentDocumentName = name
    }

    /// Belgeye özel ses tercihi anahtarı (eski tekil anahtarla uyumlu)
    static func voicePreferenceKey(for documentName: String?) -> String {
        guard let documentName, !documentName.isEmpty else { return "preferredVoiceIdentifier" }
        return "preferredVoiceIdentifier.\(documentName)"
    }

    func preferredVoiceIdentifier() -> String? {
        UserDefaults.standard.string(forKey: Self.voicePreferenceKey(for: currentDocumentName))
    }

    /// Uygulama dili değiştiğinde tüm belgelere ait kayıtlı ses seçimlerini temizler.
    static func resetAllVoicePreferences() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "preferredVoiceIdentifier")
        for key in defaults.dictionaryRepresentation().keys
            where key.hasPrefix("preferredVoiceIdentifier.") {
            defaults.removeObject(forKey: key)
        }
    }

    /// Metnin Türkçe olup olmadığını tahmin eder.
    /// Belge için dil kilitlendiyse o dil kullanılır; kilit yoksa Türkçe ve
    /// İngilizce kanıtlar birlikte tartılır (tek bir yabancı karakter çevirmez).
    func shouldReadAsTurkish(_ text: String) -> Bool {
        if let lockedReadingLanguage {
            return lockedReadingLanguage == "tr"
        }
        return detectReadingLanguage(sample: text) == "tr"
    }

    /// Bir belgenin okuma dilini metin örneğinden belirler ("tr" / "en").
    /// Karar belge düzeyinde alınır; kanıt yetersizse arayüz dili kazanır.
    func detectReadingLanguage(sample: String) -> String {
        let uiIsEnglish = UserDefaults.standard.string(forKey: "appLanguage") == "en"
        let turkishChars = sample.filter { "ıİşŞğĞ".contains($0) }.count
        let lowered = " \(sample.lowercased()) "

        let turkishWords = [" için ", " ve ", " bir ", " bu ", " ile ", " daha ", " çok ",
                            " değil ", " nasıl ", " olan ", " olarak ", " sonra ", " önce ",
                            " ama ", " çünkü ", " gibi ", " kadar ", " şimdi ", " var ", " yok ",
                            " ne ", " da ", " de ", " mi ", " sayfa ", " okuma ", " sesli "]
        let englishWords = [" the ", " and ", " of ", " to ", " in ", " is ", " that ", " for ",
                            " with ", " on ", " are ", " as ", " this ", " be ", " from ", " it ",
                            " not ", " or ", " by ", " can ", " your ", " all ", " a "]

        let trHits = turkishWords.filter { lowered.contains($0) }.count
        let enHits = englishWords.filter { lowered.contains($0) }.count
        let trScore = turkishChars * 2 + trHits * 3
        let enScore = enHits * 3

        if trScore >= 8, trScore > enScore { return "tr" }
        if enScore >= 8, enScore > trScore { return "en" }
        return uiIsEnglish ? "en" : "tr"
    }

    // MARK: - Noktalama işaretlerine göre parçalama

    /// Metni noktalama işaretlerine göre parçalara böler ve her parça için
    /// duraklama süresi belirler:
    /// - Tam durma (0.30 sn): . ! ? …
    /// - Yarım durma (0.12 sn): , ; :
    /// - Tire (0.10 sn): – —
    /// - Satır sonu (\n / \r): PDF'teki görsel satır kırılımlarıdır, duraklama yapılmaz
    private func splitForSpeech(_ text: String) -> [SpeechSegment] {
        let ns = text as NSString
        let length = ns.length
        guard length > 0 else { return [] }

        var segments: [SpeechSegment] = []
        var start = 0
        var index = 0

        func isDigit(_ ch: UInt16) -> Bool { ch >= 48 && ch <= 57 } // 0-9

        while index < length {
            let ch = ns.character(at: index)
            var pause: TimeInterval?

            switch ch {
            case 46, 33, 63, 0x2026: // . (46) ! (33) ? (63) …
                // Ondalık sayıları bölme: "3.14"
                let prevDigit = index > 0 && isDigit(ns.character(at: index - 1))
                let nextDigit = index + 1 < length && isDigit(ns.character(at: index + 1))
                if !(prevDigit && nextDigit) {
                    // "..." gibi art arda noktaları tek elipsis duraklaması say
                    var end = index
                    if ch == 46 {
                        while end + 1 < length, ns.character(at: end + 1) == 46 {
                            end += 1
                        }
                    }
                    if end > index {
                        index = end
                        pause = 0.40
                    } else {
                        pause = 0.30 // tam durma
                    }
                }
            case 44, 59, 58: // , (44) ; (59) : (58)
                pause = 0.12 // yarım durma
            case 0x2013, 0x2014: // – —
                pause = 0.10
            default:
                pause = nil
            }

            if let pause {
                if index + 1 > start {
                    let segmentText = ns.substring(with: NSRange(location: start, length: index + 1 - start))
                    segments.append(SpeechSegment(text: segmentText, offset: start, pauseAfter: pause))
                }
                start = index + 1
            }
            index += 1
        }

        if start < length {
            let segmentText = ns.substring(from: start)
            segments.append(SpeechSegment(text: segmentText, offset: start, pauseAfter: 0))
        }

        // Yalnızca boşluk/atlama karakteri içeren parçaları ele (duraksız okunsun)
        return segments.filter {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        guard let handler = highlightHandler else { return }
        // Parça içindeki konumu orijinal metne taşı (kelime vurgusu doğru yerde dursun)
        let base = segmentOffsets[ObjectIdentifier(utterance)] ?? 0
        handler(NSRange(location: base + characterRange.location, length: characterRange.length))
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        // Eski bir oturuma ait parça olabilir; yok say
        guard segmentOffsets.removeValue(forKey: ObjectIdentifier(utterance)) != nil else { return }
        remainingSegments -= 1
        if remainingSegments <= 0 {
            // Tüm metin okundu → vurgulamayı temizle ve bitiş geri çağrısını çalıştır
            highlightHandler?(nil)
            highlightHandler = nil
            let handler = finishHandler
            finishHandler = nil
            handler?()
        }
        // Parçalar arasında vurgu korunur; bir sonraki parçada kelime kelime güncellenir
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        // Yalnızca bu oturuma ait bir parça iptal edildiyse temizle
        guard segmentOffsets.removeValue(forKey: ObjectIdentifier(utterance)) != nil else { return }
        segmentOffsets.removeAll()
        remainingSegments = 0
        highlightHandler?(nil)
        highlightHandler = nil
        finishHandler = nil
    }
}

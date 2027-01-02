import SwiftUI
import AVFoundation

struct VoiceSettingsView: View {
    var documentName: String? = nil
    var readingLanguage: String? = nil

    @Environment(\.dismiss) private var dismiss
    @AppStorage("appLanguage") private var appLanguage: AppLanguage = .turkish
    @AppStorage("speechRateMultiplier") private var speechRate: Double = 0.8
    // Sessiz modda ve arka planda seslendirme (.playback kategorisi) — varsayılan açık
    @AppStorage("enableBackgroundSpeech") private var enableBackgroundSpeech: Bool = true

    @State private var turkishVoices: [AVSpeechSynthesisVoice] = []
    @State private var englishVoices: [AVSpeechSynthesisVoice] = []
    @State private var selectedIdentifier: String? = nil

    /// Ses tercihi belgeye özeldir: önceki kitabın seçimi sonrakine aktarılmaz.
    private var voiceKey: String { SpeechService.voicePreferenceKey(for: documentName) }

    var body: some View {
        NavigationView {
            List {
                // 0. Arka Plan Çalması Seçeneği (iOS 16.1.1+'de ses arka planda devam eder)
                Section {
                    Toggle(appLanguage == .turkish ? "Arka Plan Çalması" : "Background Speech", isOn: $enableBackgroundSpeech)
                        .toggleStyle(.switch)
                        .font(.subheadline)
                        .opacity(enableBackgroundSpeech ? 1 : 0.7)
                        .disabled(false)
                } header: {
                    Text(appLanguage == .turkish ? "Ekstra Ayarlar" : "Extra Settings")
                } footer: {
                    Text(appLanguage == .turkish
                         ? "Açıkken YouTube gibi sessiz modda ve arka planda okumaya devam eder (.playback). Kapatılırsa cihazın sessiz anahtarı sesi keser (.ambient)."
                         : "When on, reading continues in Silent mode and in the background, like YouTube (.playback). When off, the device's ringer switch silences speech (.ambient).")
                }

                // 1. Uygulama ve Okuma Dili Seçici
                Section(appLanguage == .turkish ? "Uygulama ve Okuma Dili" : "App & Reading Language") {
                    Picker(appLanguage == .turkish ? "Dil" : "Language", selection: $appLanguage) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.title).tag(lang)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // 2. Okuma Hızı
                Section(appLanguage == .turkish ? "Okuma Hızı" : "Reading Speed") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(appLanguage == .turkish ? "Yavaş" : "Slower")
                            Spacer()
                            Text(appLanguage == .turkish
                                 ? "Hız: %\(Int((speechRate * 100).rounded()))"
                                 : "Speed: \(Int((speechRate * 100).rounded()))%")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.tint)
                            Spacer()
                            Text(appLanguage == .turkish ? "Hızlı" : "Faster")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        Slider(value: $speechRate, in: 0.4...1.6, step: 0.05)

                        Text(appLanguage == .turkish
                             ? "Seçili hemen uygulanır ve sayfa okumada geçerli olur. %100 sistem varsayılan hızdır."
                             : "Takes effect immediately for page reading. 100% is the system default speed.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                // 3. Türkçe Sesler
                Section {
                    ForEach(turkishVoices, id: \.identifier) { voice in
                        voiceRow(voice)
                    }
                } header: {
                    Text(appLanguage == .turkish ? "Türkçe Sesler" : "Turkish Voices")
                } footer: {
                    if readingLanguage == "tr" {
                        Text(appLanguage == .turkish
                             ? "Açık kitap Türkçe algılandı; bu kitap için seçilen ses yalnızca bu kitapta geçerli."
                             : "The open book was detected as Turkish; the selected voice applies only to this book.")
                    }
                }

                // 4. İngilizce Sesler
                Section {
                    ForEach(englishVoices, id: \.identifier) { voice in
                        voiceRow(voice)
                    }
                } header: {
                    Text(appLanguage == .turkish ? "İngilizce Sesler" : "English Voices")
                } footer: {
                    if readingLanguage == "en" {
                        Text(appLanguage == .turkish
                             ? "Açık kitap İngilizce algılandı; bu kitap için seçilen ses yalnızca bu kitapta geçerli."
                             : "The open book was detected as English; the selected voice applies only to this book.")
                    }
                }
            }
            .navigationTitle(appLanguage == .turkish ? "Dil ve Ses Seçimi" : "Language & Voice")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if selectedIdentifier != nil {
                        Button(appLanguage == .turkish ? "Sıfırla" : "Reset") {
                            UserDefaults.standard.removeObject(forKey: voiceKey)
                            selectedIdentifier = nil
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(appLanguage == .turkish ? "Kapat" : "Close") { dismiss() }
                }
            }
            .onAppear {
                // Her açılışta güncel belgenin seçimini yeniden oku (eski seçim takılı kalmasın)
                UserDefaults.standard.removeObject(forKey: "preferredVoiceIdentifier")
                selectedIdentifier = UserDefaults.standard.string(forKey: voiceKey)
                loadVoices()
            }
        }
        .navigationViewStyle(.stack)
    }

    private func voiceRow(_ voice: AVSpeechSynthesisVoice) -> some View {
        Button {
            selectedIdentifier = voice.identifier
            UserDefaults.standard.set(voice.identifier, forKey: voiceKey)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(voice.name)
                        .foregroundStyle(.primary)
                    Text("\(voice.language) • \(qualityText(voice.quality))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if selectedIdentifier == voice.identifier {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                }
            }
        }
    }

    private func qualityText(_ quality: AVSpeechSynthesisVoiceQuality) -> String {
        switch quality {
        case .premium: return "Premium"
        case .enhanced: return appLanguage == .turkish ? "Gelişmiş" : "Enhanced"
        default: return appLanguage == .turkish ? "Varsayılan" : "Default"
        }
    }

    private func loadVoices() {
        let allVoices = AVSpeechSynthesisVoice.speechVoices()
        if #available(iOS 17.0, *) {
            turkishVoices = allVoices.filter { $0.language.hasPrefix("tr") && !$0.voiceTraits.contains(.isPersonalVoice) }
            englishVoices = allVoices.filter { $0.language.hasPrefix("en") && !$0.voiceTraits.contains(.isPersonalVoice) }
        } else {
            turkishVoices = allVoices.filter { $0.language.hasPrefix("tr") }
            englishVoices = allVoices.filter { $0.language.hasPrefix("en") }
        }
    }
}

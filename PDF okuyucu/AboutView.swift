import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appLanguage") private var appLanguageRaw: String = "tr"

    private let turquoisePrimary = Color(red: 0.05, green: 0.62, blue: 0.68)
    private let turquoiseBright = Color(red: 0.12, green: 0.78, blue: 0.80)
    private let turquoiseDark = Color(red: 0.02, green: 0.42, blue: 0.48)

    private var isEn: Bool { appLanguageRaw == "en" }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // 1. ÜST KART: Yapımcı ve İletişim Bilgileri
                    VStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(turquoisePrimary.opacity(0.14))
                                .frame(width: 72, height: 72)
                            Image(systemName: "doc.text.fill")
                                .font(.system(size: 32))
                                .foregroundColor(turquoisePrimary)
                        }

                        Text(isEn ? "PDF Reader" : "PDF Okuyucu Duo")
                            .font(.title2.weight(.bold))

                        Text(isEn ? "Developer: Dr. Talat Özünal" : "Yapımcı: Dr. Talat Özünal")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)

                        Text(isEn ? "Turkish & English Edition • Feedback & Support" : "Türkçe & İngilizce Sürüm • Geri Bildirim & Destek")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Color.orange.opacity(0.16), in: Capsule())
                            .foregroundColor(.orange)

                        Text(isEn
                             ? "For missing info, bug reports, and improvement suggestions, feel free to send an email directly:"
                             : "Eksik bilgi, hata bildirimi ve geliştirme önerileriniz için doğrudan e-posta gönderebilirsiniz:")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)

                        Link(destination: URL(string: "mailto:ozunaltalat@gmail.com")!) {
                            HStack(spacing: 8) {
                                Image(systemName: "envelope.fill")
                                Text("ozunaltalat@gmail.com")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    colors: [turquoisePrimary, turquoiseBright],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: Capsule()
                            )
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 3)

                    // 2. BÖLÜM: Uygulama Nedir & Nasıl Kullanılır?
                    VStack(alignment: .leading, spacing: 12) {
                        Text(isEn ? "What is this App & How to Use?" : "Uygulama Nedir & Nasıl Kullanılır?")
                            .font(.headline.weight(.bold))
                            .foregroundColor(turquoiseDark)
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            infoRow(
                                icon: "doc.badge.plus",
                                iconColor: turquoisePrimary,
                                title: isEn ? "1. Adding & Organizing PDFs" : "1. PDF Ekleme ve Klasörleme",
                                description: isEn
                                ? "Tap the '+' button at the top right to import PDF files from your device and organize them into subject folders."
                                : "Sağ üstteki '+' butonuna dokunarak cihazınızdaki PDF dosyalarını içe aktarabilir, belgelerinizi ders veya konu klasörlerine ayırabilirsiniz."
                            )
                            Divider().padding(.leading, 48)

                            infoRow(
                                icon: "globe",
                                iconColor: .teal,
                                title: isEn ? "2. English Language & Reading Support" : "2. İngilizce Dil Eklentisi ve Okuma Desteği",
                                description: isEn
                                ? "English language support is now built-in! Switch between TR and EN from the top bar or 'Select Voice' menu to read English PDFs with native English pronunciation and OCR accuracy."
                                : "Uygulamaya İngilizce dil desteği eklenmiştir! Üst bardaki TR/EN butonundan veya okuyucu içindeki 'Ses Seç' menüsünden dili İngilizceye çevirerek İngilizce PDF belgelerini doğru telaffuzla sesli dinleyebilir ve OCR ile tarayabilirsiniz."
                            )
                            Divider().padding(.leading, 48)
                            infoRow(
                                icon: "text.viewfinder",
                                iconColor: .blue,
                                title: isEn ? "3. OCR (Text Recognition)" : "3. OCR (Metin Tarama)",
                                description: isEn
                                ? "Use the OCR menu in the reader toolbar to extract selectable text from scanned or image-based Turkish and English PDF pages."
                                : "Taranmış veya resim formatındaki Türkçe ve İngilizce PDF sayfalarındaki yazıları metne dönüştürmek için okuyucu üst barındaki OCR menüsünü kullanın."
                            )
                            Divider().padding(.leading, 48)

                            infoRow(
                                icon: "speaker.wave.2.fill",
                                iconColor: .green,
                                title: isEn ? "4. Text-to-Speech (TTS)" : "4. Sesli Okuma (TTS)",
                                description: isEn
                                ? "Tap the speaker icon to listen to the current page, stop playback, or select from installed Turkish and English system voices."
                                : "Hoparlör ikonuna dokunarak açık olan sayfayı sesli dinleyebilir, durdurabilir veya cihazınızda yüklü Türkçe ve İngilizce sesler arasından seçim yapabilirsiniz."
                            )
                            Divider().padding(.leading, 48)

                            infoRow(
                                icon: "pencil.tip",
                                iconColor: .orange,
                                title: isEn ? "5. Notes, Highlights & Export" : "5. Not Alma, İşaretleme ve Dışa Aktarma",
                                description: isEn
                                ? "Highlight text, draw freely, and export your notes or annotated PDF documents."
                                : "Metinleri fosforlu kalemle işaretleyebilir, serbest çizim yapabilir, notlarınızı ve düzenlenmiş PDF'yi dışa aktarabilirsiniz."
                            )
                        }
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 2)
                    }

                    // 3. BÖLÜM: iOS Sürümü ve Sistem Kısıtlamaları
                    VStack(alignment: .leading, spacing: 12) {
                        Text(isEn ? "iOS Version & Known Limitations" : "iOS Sürümü ve Bilinen Kısıtlamalar")
                            .font(.headline.weight(.bold))
                            .foregroundColor(turquoiseDark)
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            infoRow(
                                icon: "waveform.circle.fill",
                                iconColor: .purple,
                                title: isEn ? "Downloading Enhanced Turkish & English Voices" : "Gelişmiş Türkçe ve İngilizce Sesleri İndirme",
                                description: isEn
                                ? "Due to Apple security policies, enhanced/natural Turkish and English voices cannot be downloaded automatically inside the app. Go to iPhone Settings > Accessibility > Spoken Content > Voices to download additional voices."
                                : "Apple güvenlik politikaları gereği gelişmiş/doğal Türkçe ve İngilizce sesler uygulama içinden otomatik indirilemez. Yeni Türkçe veya İngilizce sesler için iPhone Ayarlar > Erişilebilirlik > Konuşma İçeriği > Sesler yolunu kullanın."
                            )
                            Divider().padding(.leading, 48)

                            infoRow(
                                icon: "iphone.gen2",
                                iconColor: .gray,
                                title: isEn ? "iOS 16 & iOS 17+ Differences" : "iOS 16 ve iOS 17+ Farklılıkları",
                                description: isEn
                                ? "On iOS 16 devices, only standard system voices (e.g., Yelda for Turkish, Samantha for English) are supported. Newer features like Personal Voice require iOS 17.0 or later."
                                : "iOS 16 sürümlerinde yalnızca cihazda yüklü standart sistem sesleri (ör. Türkçe için Yelda, İngilizce için Samantha) desteklenir. Kişisel Ses (Personal Voice) gibi yeni sistem özellikleri yalnızca iOS 17.0 ve üzeri cihazlarda bulunur."
                            )
                            Divider().padding(.leading, 48)

                            infoRow(
                                icon: "doc.text.magnifyingglass",
                                iconColor: .red,
                                title: isEn ? "Image-Based PDF Files" : "Resim Tabanlı PDF Dosyaları",
                                description: isEn
                                ? "For scanned PDFs without a selectable text layer, run 'OCR: Current Page' first before using Text-to-Speech."
                                : "İçinde seçilebilir metin katmanı bulunmayan (fotoğraf/tarama) PDF belgelerinde sesli okuma yapabilmek için önce 'OCR: Bu Sayfa' işlemini çalıştırmanız gerekir."
                            )
                        }
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 2)
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(isEn ? "About & Help" : "Hakkında & Yardım")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEn ? "Close" : "Kapat") {
                        dismiss()
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func infoRow(icon: String, iconColor: Color, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(iconColor)
                .frame(width: 28, height: 28)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
    }
}


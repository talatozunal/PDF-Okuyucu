# PDF Okuyucu Duo (iOS) — v1.0

SwiftUI + PDFKit ile geliştirilmiş, **ikili dil (Türkçe + İngilizce) sesli okuma** ve OCR destekli iPhone PDF okuyucu.

**ÖNE ÇIKAN: İki Dil Desteği!**  
Uygulama dili (UI) Türkçe ise metin Türkçe, İngilizce ise metin İngilizce olarak seslendirilir. Metin Türkçe kelime içeriyorsa otomatik Türkçe, İngilizce kelime içeriyorsa İngilizce olarak okunur.
Tüm veriler (belgeler, yer imleri, klasörler, okuma konumları) cihazda tutulur; konum ayrıca iCloud KVS ile eşitlenir.

## Özellikler

### Okuma
- Tek sayfa sürekli dikey kaydırma, sayfa küçük resim şeridi
- Normal / Sepya / Gece okuma modları
- Belge içi arama (Türkçe karakter uyumlu)
- Son açılan belgeler, yer imleri, "Sayfaya Git", "Başa Dön" / "Sona Git"
- Okuma konumunu hatırlama (yerel + iCloud)

### Sesli okuma
- **İki dil desteği:** Uygulama dili (UI) Türkçe ise metin Türkçe, İngilizce ise metin İngilizce olarak seslendirilir
- `AVSpeechSynthesizer` ile Türkçe / İngilizce seslendirme, ses ve hız ayarları
- Noktalama tabanlı doğal duraklamalar; PDF satır kırılımlarında duraksama yapılmaz
- Türkçe diksiyon normalizasyonu: sayılar, sıra sayıları, yüzdeler, ondalıklar, kısaltmalar ve semboller konuşma diline çevrilir
- Okunan kelime **PDF sayfası üzerinde sarı** olarak vurgulanır (geçici, dosyaya kaydedilmez)
- Metin katmanı olmayan taranmış sayfalarda Vision OCR ile otomatik okuma
- "Bölümleri Aç & Oku", "Tamamını Oku"; sayfa değiştiğinde eski ses kesilir ve yeni sayfadan devam eder
- **Sessiz modda ve arka planda ses:** Varsayılan `AVAudioSession.Category.playback` kullanılır (YouTube / müzik uygulamaları gibi); cihazın yanındaki Ring/Silent anahtarı kapalıyken de seslendirme devam eder. Ses ayarlarındaki **Arka Plan Çalması** kapatılırsa `.ambient` kullanılır ve sessiz anahtar sesi keser.

### Bölümler ve klasörler
- Otomatik bölüm başlığı tespiti ve kalıcı önbellek
- Sabit "Tümü" + sınırsız özel klasör; klasör yeniden adlandırma ve boşsa silme
- Yer imleri ve bölümler ekranı

## Gereksinimler
- iOS 16.1.1+
- Xcode 16+ (Swift 5)
- Türkçe seslendirme için cihazda `tr-TR` sesi yüklü olmalı (Ayarlar > Erişilebilirlik > Konuşma İçeriği > Sesler)

## Derleme
1. `PDF okuyucu.xcodeproj` dosyasını Xcode ile açın.
2. Hedefte kendi Apple Developer hesabınızı (Signing & Capabilities > Team) seçin.
3. iPhone veya Simulator seçip derleyin (`⌘R`).

Komut satırıyla doğrulama:

```bash
xcodebuild -project "PDF okuyucu.xcodeproj" -scheme "PDF okuyucu Duo" \
  -destination 'generic/platform=iOS Simulator' -configuration Debug build
```

## Demo PDF'ler
Uygulama paketinde `Demo Turkish.pdf` (Türkçe) ve `Demo English.pdf` (İngilizce) bulunur.
İlk açılışta `DocumentStore` bu dosyaları uygulamanın `Documents` klasörüne kopyalayıp "Tüm Belgeler" listesine ekler; böylece ek dosya içe aktarmadan sesli okuma ve sarı kelime vurgusu denenebilir. Kullanıcı bir demo dosyasını sildiğinde bir daha otomatik eklenmez.

## Yapı
| Dosya | Görev |
|---|---|
| `PDF okuyucu/ContentView.swift` | Belge listesi, klasör çubuğu, bölüm sayfası |
| `PDF okuyucu/ReaderView.swift` | Okuyucu, gezinme, seslendirme akışı, sarı vurgu |
| `PDF okuyucu/PDFKitView.swift` | PDFKit `UIViewRepresentable` köprüsü |
| `PDF okuyucu/SpeechService.swift` | TTS motoru, parçalama, duraklamalar, ses/hız seçimi |
| `PDF okuyucu/TurkishSpeechNormalizer.swift` | Türkçe diksiyon normalizasyonu ve vurgu konum eşlemesi |
| `PDF okuyucu/OCRService.swift` | Vision tabanlı Türkçe/İngilizce OCR |
| `PDF okuyucu/Models.swift` | Veri modelleri ve bölüm tespiti |
| `PDF okuyucu/DocumentStore.swift` | Belge/klasör/konum kalıcılığı |
| `PDF okuyucu/CloudSyncService.swift` | iCloud KVS konum eşitleme |

## Lisans
MIT — bkz. [LICENSE](LICENSE).

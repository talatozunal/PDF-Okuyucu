# App Store Connect — v1.0 Hazırlık

## 1. Apple Developer Portal (yükleme öncesi zorunlu)
1. **App ID**: `talatev.pdf.okuyucu.PDF-okuyucu` (Bundle ID projeyle birebir aynı olmalı).
2. **Capabilities**: `iCloud` → **Key-value storage** açılmalı.
   - `PDF Okuyucu Duo.entitlements` içindeki `com.apple.developer.ubiquity-kvstore-identifier` anahtarı bu olmadan Archive/Upload sırasında reddedilir.
   - iCloud yalnızca okuma konumunu kullanıcı kendi iCloud'unda tutar; herhangi bir sunucuya veri gönderilmez.
3. **Signing**: Xcode → Target → Signing & Capabilities → Team: `9E2L8395Y8` (Automatic).
4. **Version / Build**: `MARKETING_VERSION = 1.0`, `CURRENT_PROJECT_VERSION = 1` (sonraki yüklemelerde build numarasını artırın).
5. **Archive**: `Product → Archive → Distribute App → App Store Connect → Upload`.

## 2. Uygulama içi kontroller (tamamlandı)
| Kontrol | Durum |
|---|---|
| Özel `Info.plist` bağlı (`INFOPLIST_FILE`) | ✅ |
| `CFBundleDisplayName` = `PDF Okuyucu Duo`, `CFBundleDevelopmentRegion` = `tr` | ✅ |
| `UISupportsDocumentBrowser` + `com.adobe.pdf` (Dosyalar uygulamasına entegre) | ✅ |
| `PrivacyInfo.xcprivacy` (UserDefaults `CA92.1`, izleme yok, veri toplama yok) | ✅ |
| `ITSAppUsesNonExemptEncryption = false` (şifreleme beyanı otomatik geçilir) | ✅ |
| iCloud entitlements bağlı (`CODE_SIGN_ENTITLEMENTS`) | ✅ |
| App Icon 1024×1024 PNG, alpha yok | ✅ |
| Minimum iOS 16.1.1, iPhone + iPad | ✅ |
| `UISupportedInterfaceOrientations` + `~ipad`: 4 yönün tamamı (iPad multitasking) | ✅ |

## 3. App Store Connect alanları

| Alan | Önerilen değer |
|---|---|
| **App Name** | `PDF Okuyucu Duo` (alersa `PDF Okuyucu Duo Sesli`) |
| **Subtitle** (30 karakter) | `Sesli okuma, OCR, bölümler` |
| **Promotional Text** (170, isteğe bağlı; yeni sürüm göndermeden dilediğiniz zaman değiştirilebilir) | TR: `Türkçe ve İngilizce sesli okuma, sayfa üstü sarı kelime vurgusu, OCR, bölümler ve özel klasörler. İlk açılışta demo PDF'ler hazır; tüm veriler cihazınızda kalır.` (161)<br>EN: `Turkish & English read-aloud with live yellow word highlighting, OCR, chapters and custom folders. Demo PDFs included on first launch; everything stays on your device.` (167) |
| **Primary Category** | Kitaplar (Books) |
| **Secondary Category** | Üretkenlik (Productivity) |
| **Age Rating** | 4+ |
| **Copyright** | `2026 talatozunal` |
| **Keywords** (100, boşluksuz) | `pdf,okuyucu,sesli,tts,ocr,kitap,belge,reader,sesliokuma,bolum` |
| **Support URL** | GitHub repo adresi |
| **Privacy Policy URL** | "Veri toplanmaz" seçilirse zorunlu değil; yine de bir URL yayınlamanız önerilir |

### Açıklama (Türkçe)
```
PDF Okuyucu Duo, PDF belgelerini okumak ve sesli dinlemek için tasarlanmış, tamamen yerel çalışan bir iOS uygulamasıdır.

ÖNE ÇIKAN ÖZELLİKLER

• Türkçe sesli okuma: AVSpeechSynthesizer ile doğal Türkçe telaffuz, ayarlanabilir ses ve hız, noktalama tabanlı duraklamalar.
• Akıllı diksiyon: Sayılar, sıra sayıları, yüzdeler, ondalıklar, tarihler ve kısaltmalar konuşma diline çevrilir.
• Kelime kelime sarı vurgu: Okunan kelime doğrudan PDF sayfası üzerinde sarıyla vurgulanır (dosyaya kaydedilmez).
• Otomatik OCR: Metin katmanı olmayan taranmış sayfalar Vision ile Türkçe/İngilizce taranıp seslendirilir.
• Bölümler: Bölüm başlıkları otomatik bulunur; bölüm bölüm veya tüm kitabı baştan sona dinleyebilirsiniz.
• Klasörler: Sabit "Tümü" ve sınırsız özel klasörle kitaplığınızı düzenleyin.
• Okuma konumu: Kaldığınız sayfayı hatırlar, yerel olarak ve iCloud ile eşitler.
• Arama, yer imleri, "Sayfaya Git", gece/sepya modu, Dosyalar uygulamasıyla entegrasyon.

GİZLİLİK
Belgeleriniz, yer imleriniz ve okuma geçmişiniz yalnızca cihazınızda saklanır. Reklam, analiz veya üçüncü taraf sunucu yoktur; internet bağlantısı gerekmez.
```

### Description (English)
```
PDF Reader is an offline-first iOS app for reading and listening to PDF documents.

HIGHLIGHTS

• Turkish & English text-to-speech with adjustable voice, speed and punctuation-aware pauses.
• Natural diction: numbers, ordinals, percentages, decimals and abbreviations are spoken naturally.
• Live word highlighting directly on the PDF page (temporary, never written to the file).
• Automatic OCR for scanned pages using Apple Vision (Turkish / English).
• Automatic chapter detection; listen chapter by chapter or read the whole book aloud.
• Unlimited custom folders plus an always-available "All" view.
• Remembers your reading position locally and syncs via iCloud Key-Value Storage.
• Search, bookmarks, Go to Page, night/sepia themes and Files app integration.

PRIVACY
Your documents, bookmarks and reading history stay on your device. No ads, analytics, accounts or third-party servers; works completely offline.
```

### Sürüm notları (What's New — 1.0)
```
İlk sürüm: Türkçe/İngilizce sesli okuma, sayfa üstü sarı kelime vurgusu, otomatik OCR, bölüm tespiti, özel klasörler, arama, yer imleri ve iCloud konum eşitleme.
```

### App Review için özel not
```
Uygulama hesap, giriş veya abonelik gerektirmez; incelenen herhangi bir PDF ile doğrulanabilir.
Uygulama ilk açıldığında paket içindeki `Demo Turkish.pdf` ve `Demo English.pdf` otomatik olarak
belge listesine eklenir; inceleme için bu dosyaları doğrudan açabilirsiniz.
"Seslendir" ile sesli okumayı ve sarı kelime vurgusunu, "OCR" ile taranmış sayfa taramasını,
alt çubukla sayfa gezinmeyi deneyebilirsiniz.
```

## 4. App Privacy anketi (App Store Connect)
- **Tracking**: Hayır (`NSPrivacyTracking = false`)
- **Data Collected**: `Veri toplanmaz` (Belgeler ve okuma konumu yalnızca cihazda / kullanıcının kendi iCloud alanında; geliştiriciye veya üçüncü tarafa aktarılmaz.)
- **Third-party SDK**: Yok (yalnızca Apple yerel framework'leri: PDFKit, Vision, AVFoundation, SwiftUI)

## 5. Ekran görüntüleri
- **iPhone 17 Pro (1206×2622 px, 6.3" Dynamic Island / medium display) yeterlidir.** Apple'ın zorunlu tek iPhone yuvası budur; App Store Connect diğer iPhone boyutlarına otomatik ölçekler. 1320×2868 (6.9" Pro Max) artık zorunlu değil, isteğe bağlıdır.
- **iPad desteği etkin olduğu için** ayrıca en az bir **13" iPad** ekran görüntüsü gerekir (2064×2752 px PNG; 12.9" 2048×2732 de kabul edilir).
- Format: PNG/JPEG, alpha (şeffaflık) yok; en az 1, en fazla 10 görüntü.
- Önerilen akış: Belge listesi (demo PDF'lerle) → okuyucu + sarı vurgu → bölüm ekranı → OCR sonucu → gece modu → klasörler.
- Simülatörden alınabilir: `xcrun simctl io <device> screenshot <dosya.png>`.

## 6. SDK sürümü (ITMS-90725) — Nisan 2027
Bu proje şu an **Xcode 26.2 / iOS 26.2 SDK** ile derleniyor. App Store Connect'in gönderdiği
"SDK version issue" mesajı **önceden bildirimdir, reddedilme değildir**: Nisan 2027'ye kadar
26.2 SDK ile yükleme kabul edilir. **Nisan 2027'den itibaren** yeni yüklemeler için
**iOS 27 SDK (Xcode 27+)** zorunludur (ayrıca deployment target ≥ iOS 15).

Yapılacaklar:
1. macOS Tahoe 26.6+ ve Apple silicon Mac üzerine Xcode 27 kur (`xcode-select -s`).
2. Eski archive'ı yeniden yüklemeyin; **Xcode 27 ile yeni bir Archive** alın.
3. Doğrulama: `xcrun --sdk iphoneos --show-sdk-version` → `27.x`,
   archive içindeki `Info.plist` → `DTSDKName = iphoneos27.x`.
4. Build numarasını artırıp yükleyin.

Proje bu geçiş için hazır: deployment target `16.1.1` (≥ 15), `UILaunchScreen` tanımlı,
SwiftUI `@main App` ile UIScene yaşam döngüsü etkin.

## 7. Yayın öncesi son kontrol
- [ ] Apple Developer Portal'da iCloud Key-value storage açıldı
- [ ] Nisan 2027 öncesi Xcode 27 / iOS 27 SDK ile yeni archive alındı
- [ ] `Product → Archive` ve `Validate App` hatasız
- [ ] Gerçek iPhone'da Türkçe ses + sarı vurgu + OCR denendi
- [ ] Ekran görüntüleri ve App Privacy anketi dolduruldu
- [ ] "Submit for Review"

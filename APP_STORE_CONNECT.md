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
| `UISupportedInterfaceOrientations`: 4 yönün tamamı (iPad multitasking; `~ipad` ayrı anahtarı gerekmiyor) | ✅ |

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
| **Keywords** (100 karakter, virgülle ayrılmış, boşluksuz; uygulama adı ve alt başlıktaki kelimeler tekrarlanmaz) | TR: `tts,kitap,seslendirme,dinle,e-kitap,tarama,vurgu,klasor,yerimleri,arama,gece,sepya,belge,icloud` (95)<br>EN: `tts,audiobook,listen,book,scan,highlight,bookmarks,folders,search,night,offline,reader,document` (95) |
| **Support URL** | GitHub repo adresi |
| **Privacy Policy URL** | "Veri toplanmaz" seçilirse zorunlu değil; yine de bir URL yayınlamanız önerilir |

### Açıklama (Türkçe) — 4000 karakter sınırı
```
PDF Okuyucu Duo, PDF belgelerini okumak ve sesli dinlemek için tasarlanmış, tamamen cihazınızda çalışan bir iPhone ve iPad okuyucusudur. Hesap, abonelik veya internet bağlantısı gerektirmez.

İlk açılışta paket içindeki örnek Türkçe ve İngilizce PDF'ler otomatik olarak belge listesine eklenir; uygulamayı hemen deneyebilirsiniz.

ÖNE ÇIKAN ÖZELLİKLER

• Doğal Türkçe ve İngilizce sesli okuma: Metnin dilini otomatik algılar; ayarlanabilir ses ve okuma hızı, noktalama tabanlı duraklamalar sunar.
• Akıllı diksiyon: Sayılar, sıra sayıları, yüzdeler, ondalıklar, tarihler ve kısaltmalar konuşma diline çevrilir; satır kırılımlarında gereksiz duraklama yapılmaz.
• Sayfa üstü sarı kelime vurgusu: Okunan kelime doğrudan PDF sayfası üzerinde sarıyla vurgulanır; dosyaya kaydedilmez.
• Sessiz modda ve arka planda ses: Cihazın sessiz anahtarı kapalıyken de müzik/video uygulamaları gibi seslendirme devam eder; isterseniz ayarlardan kapatabilirsiniz.
• Otomatik OCR: Metin katmanı olmayan taranmış sayfalar Apple Vision ile Türkçe/İngilizce taranıp okunur.
• Bölümler: Bölüm başlıkları otomatik bulunup önbelleğe alınır; "Bölümleri Aç & Oku" veya "Tamamını Oku" ile dinleyebilirsiniz.
• Klasörler: Sabit "Tümü" görünümü ve sınırsız özel klasörle kitaplığınızı düzenleyin.
• Paylaşım: Açık PDF'i AirDrop, Dosyalar, Mesajlar veya Mail ile paylaşın.
• Okuma konumu: Kaldığınız sayfayı hatırlar, yerel olarak saklar ve iCloud ile eşitler.
• Okuma araçları: Normal / Sepya / Gece modları, belge içi arama, yer imleri, "Başa Dön", "Sayfaya Git", sayfa küçük resimleri ve Dosyalar uygulamasıyla entegrasyon.

GİZLİLİK
Belgeleriniz, yer imleriniz, klasörleriniz ve okuma geçmişiniz yalnızca cihazınızda kalır. Reklam, analiz veya üçüncü taraf sunucu yoktur.
```

### Description (English) — 4000 character limit
```
PDF Okuyucu Duo is an offline-first iPhone and iPad reader for reading and listening to PDF documents. No account, subscription or internet connection required.

Sample Turkish and English PDFs are added to your library automatically on first launch, so you can try every feature right away.

HIGHLIGHTS

• Natural Turkish & English text-to-speech: automatically detects the language of the text, with adjustable voice, reading speed and punctuation-aware pauses.
• Smart diction: numbers, ordinals, percentages, decimals, dates and abbreviations are spoken naturally, without pauses at PDF line breaks.
• Live yellow word highlighting directly on the PDF page (temporary, never written to the file).
• Plays in Silent mode and in the background: like music or video apps, audio continues even when the ring/silent switch is off; can be turned off in settings.
• Automatic OCR: scanned pages without a text layer are recognized and read aloud with Apple Vision (Turkish / English).
• Chapters: chapter headings are detected automatically and cached; listen chapter by chapter or play the whole book.
• Folders: an always-available "All" view plus unlimited custom folders to organize your library.
• Sharing: export and share the open PDF via AirDrop, Files, Messages or Mail.
• Reading position: remembers the page where you left off, stored locally and synced via iCloud.
• Reading tools: Normal / Sepia / Night themes, in-document search, bookmarks, Back to Start, Go to Page, page thumbnails and Files app integration.

PRIVACY
Your documents, bookmarks, folders and reading history stay on your device. No ads, analytics, accounts or third-party servers.
```

### Sürüm notları (What's New — 1.0)
```
İlk sürüm: Türkçe/İngilizce sesli okuma, sayfa üstü sarı kelime vurgusu, otomatik OCR, bölüm tespiti, özel klasörler, arama, yer imleri ve iCloud konum eşitleme.
```

### App Review için özel not (Review Information / Notes for Review)
```
PDF Okuyucu Duo, hesap, giriş, abonelik veya internet bağlantısı gerektirmez. İnceleme için
herhangi bir ek dosya yüklemeniz gerekmez: uygulama ilk açıldığında paket içindeki
"Demo Turkish.pdf" ve "Demo English.pdf" örnek belgelerini otomatik olarak "Tümü" listesine
kopyalar. Bu iki dosyayı doğrudan açarak tüm özellikleri test edebilirsiniz.
(Bir demo dosyası silinirse bir daha otomatik eklenmez; temiz kurulum için uygulamayı silip
yeniden yükleyin.)

TEST ADIMLARI

1) Sesli okuma ve sarı vurgu: "Demo Turkish.pdf" açın → üst bardaki "Seslendir" düğmesine
   dokunun. Türkçe metin doğal telaffuzla okunur ve okunan kelime PDF sayfasının üzerinde
   sarı olarak vurgulanır (vurgu dosyaya kaydedilmez). Sayfayı kaydırdığınızda önceki ses
   kesilir ve yeni sayfadan devam eder. Okuma dili belge açılırken bir kez belirlenir ve
   tüm sayfalarda sabit kalır: "Demo English.pdf" her sayfasında İngilizce sesle okunur
   (2. sayfadaki tek Türkçe cümle sesi değiştirmez), "Demo Turkish.pdf" Türkçe sesle okunur.
   Not: Cihazda Türkçe ses yüklü olmalıdır (Ayarlar > Erişilebilirlik > Konuşma İçeriği >
   Sesler > Türkçe; örn. Yelda). iOS simülatöründe varsayılan Türkçe ses hazırdır.
   Okuma dili ve ses tercihi belgeye özeldir: önceki kitapta seçilen ses sonrakine
   aktarılmaz; "Ayar" ekranı her açılışta açık kitabın diline göre sıfırlanır.

2) Ses ayarları: Üst bardaki "Ayar" ile ses, okuma hızı, uygulama dili ve "Arka Plan Çalması"
   seçilebilir. "Arka Plan Çalması" açıkken (varsayılan) AVAudioSession .playback kullanılır;
   cihazın yanındaki Ring/Silent anahtarı kapalı olsa da ve uygulama arka planda olsa da
   seslendirme devam eder. Kapatıldığında .ambient kullanılır ve sessiz anahtar sesi keser.

3) Paylaşım (build 4): Okuyucudaki "Paylaş" düğmesi açık PDF'i geçici dosyaya yazıp
   UIActivityViewController ile paylaşım sayfasını açar (AirDrop, Dosyalar, Mesajlar, Mail).

4) OCR: "OCR" düğmesi sayfayı Apple Vision ile tarar ve sonucu gösterir; metin katmanı
   olmayan taranmış PDF'lerde de okuma devam eder.

5) Bölümler ve klasörler: Belge listesinde "Bölümleri Aç & Oku" veya "Tamamını Oku" ile
   sesli dinleme başlatılabilir. Sabit "Tümü" görünümü ve sınırsız özel klasörler mevcuttur.
   Arama, yer imleri, "Başa Dön", "Sayfaya Git", normal/sepya/gece modları da üst/alt
   çubuklardan erişilebilir.

DİĞER BİLGİLER
- Tüm veriler cihazda saklanır; veri toplanmaz, reklam/analiz/üçüncü taraf sunucu yoktur,
  şifreleme kullanılmaz (ITSAppUsesNonExemptEncryption = false).
- iCloud Key-Value Storage yalnızca okuma konumu eşitlemesi için kullanılır (entitlement
  Apple Developer hesabında etkin olmalıdır); iCloud olmadan da uygulama tam çalışır.
- iPhone ve iPad desteklenir; iPad çoklu görev için 4 yönün tamamı tanımlıdır.
- Minimum iOS 16.1.1. Sürüm 1.0, build 4 (paylaşım sayfası + belge bazlı sabit okuma dili + belgeye özel ses tercihi + iPad 4 yön düzeltmeleri bu build'de).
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

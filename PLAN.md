# Hızlı Çeviri — Tasarım ve Geliştirme Planı

⌘ tuşuna basılı tutup metin seçildiğinde, seçili metni otomatik çeviren menü çubuğu uygulaması.
Bu dosya hem ürün planını hem de tasarım sözleşmesini içerir.

---

## 0. Mevcut durum

| Parça | Durum |
|---|---|
| `~/Desktop/MacApp` klasörü | hazır |
| `Sources/` (monitör, seçim okuyucu, çevirici, panel, uygulama vekili) | çalışıyor |
| `Info.plist` (LSUIElement, `com.local.hizliceviri`) | hazır |
| `build.sh` (swiftc → .app → ad-hoc codesign) | çalışıyor |
| Çeviri uç noktası testi (`test_translate.sh`) | geçti ("Hello world…" → "Merhaba dünya…") |
| Yüzen panel | ekranda açılıyor (440×131, floating layer) |
| `--demo` argümanı | örnek içerikle panel önizlemesi |
| `tools/make_icon.swift` | hazır — `build.sh` 16→1024 `icns` üretir |
| Tasarım (yumuşak koyu + temalar) | hazır |
| Ayar penceresi | hazır (4 sekme) |

---

## 1. Ürün tanımı

- Menü çubuğunda yaşayan, Dock'ta görünmeyen yardımcı uygulama (`LSUIElement`).
- ⌘ basılı tutup fareyle metin seçilince, seçim biter bitmez çeviri imlecin yanında açılan panelde görünür.
- Hedef dil menüden ve ayarlardan seçilir (varsayılan Türkçe).
- Seçilen metin zaten hedef dildeyse otomatik olarak diğer dile (TR↔EN) çevrilir.

## 2. Teknik akış

| Adım | Bileşen | Not |
|---|---|---|
| Seçim hareketini yakala | `SelectionMonitor` | Global `leftMouseDown/Up`, ⌘ bayrağı + 3px eşiği + 300ms debounce |
| Seçili metni al | `SelectionReader` | Önce AX `kAXSelectedText`; olmazsa ⌘C simülasyonu, pano anlık görüntüsü alınır ve geri yüklenir |
| Çevir | `Translator` | Google gtx uç noktası, anahtarsız; 900+ karakterde POST, 15s timeout |
| Göster | `TranslationPanel` | Borderless non-activating `NSPanel`, imleç yanına konumlanır, ekran dışına taşmaz |
| Kapat | Panel | Dışarı tıklama, Esc, çarpı |

---

## 3. Görsel dil: "Keskin Siyah"

> **Güncelleme (14.12.2026):** Kullanıcı isteğiyle daha yumuşak bir görünüme geçildi: zemin `#141414`, köşe yuvarlaması 10px, kenarlık beyaz %55, sol vurgu çizgisi kaldırıldı, yazılar küçültüldü (gövde 13, kaynak 10, etiket 9). Yazı boyutu seçenekleri 11/13/15. Vurgu rengi yalnız buton, ⌘E rozeti ve yükleniyor metninde kullanılıyor. Aşağıdaki tablo ilk tasarımdır.

**Temel kural:** köşe yuvarlaması yok (radius 0), blur yok, gölge yok. Sadece keskin kenarlar, 1px hairline çizgiler, saf siyah zemin. Panel "cam" değil, "kesilmiş plaka" gibi durur.

| Öğe | Değer |
|---|---|
| Zemin | `#000000` saf siyah (opak, blur yok) |
| Kenarlık | 1px, `#FFFFFF` %12 → temaya göre vurgu rengi %100 |
| Ayırıcı | 1px, `#FFFFFF` %8 |
| Ana metin | `#FFFFFF`, SF Mono 15px, satır aralığı 1.35 |
| Etiket / üst bilgi | SF Mono 10px, `UPPERCASE`, harf aralığı +1.2, %45 beyaz |
| Vurgu (imleç, buton, ⌘) | Temaya bağlı neon |
| Panel ölçüsü | 460 genişlik, 8px iç boşluk, 0 radius |
| Buton | Kenarlıksız metin butonu, `[ KOPYALA ]` köşeli parantez stili, hover'da vurgu rengi + ters zemin |
| Giriş animasyonu | 90ms, alfa 0→1 + 4px yukarı kayma (snap, yay yok) |
| Kapanış | 60ms alfa sönümü |

### Panel yerleşimi

```
┌────────────────────────────────────────────┐
│ INGILIZCE › TURKCE                 ✕       │  ← 10px, %45
├────────────────────────────────────────────┤
│ the quick brown fox jumps over…            │  ← 11px, %40, max 2 satır
│                                            │
│ HIZLI KAHVERENGI TILKI TEMBEL              │  ← 15px SF Mono, beyaz
│ KOPEGIN UZERINDEN ATLAR.                   │
│                                            │
│ [ KOPYALA ]                    ⌘E          │  ← 10px, vurgu rengi
└────────────────────────────────────────────┘
```

- Uzun çeviri 320px'de kaydırmalı, ince 2px kaydırma çubuğu (overlay).
- Sol kenarda 2px dikey vurgu çizgisi = aktif tema rengi (imza detayı).
- Yükleniyor: `ÇEVİRİLİYOR` + yanıp sönen `▌` imleci. Nokta animasyonu yok.
- Hata: vurgu kırmızıya döner, `HATA: BAĞLANTI YOK` mono büyük harf.

---

## 4. Viral temalar (hazır presetler)

Her tema: arka plan `#000`, metin beyaz, tek vurgu rengi. Seçim `UserDefaults`'ta saklanır.

| Tema | Vurgu | Hissi |
|---|---|---|
| **Acid** (varsayılan) | `#CCFF00` asit yeşili | terminal + streetwear, en çok paylaşılan görünüm |
| **Phosphor** | `#00FF88` fosfor yeşili | eski terminal / Matrix |
| **Vapor** | `#FF2E9A` magenta + `#00E5FF` ikincil | vaporwave |
| **Brutal** | `#FFFFFF` | tamamen siyah-beyaz, tipografi öne çıkar |
| **Crimson** | `#FF3B30` | agresif, uyarı estetiği |
| **Ultra** | `#7C4DFF` mor | AI/neon |

Gradyan yalnızca 1px kenarlıkta ve panelin sol çizgisinde kullanılır (Vapor/Ultra). Zemin asla gradyan olmaz — "keskin siyah" korunur.

---

## 5. Ayar menüsü

Menü çubuğu menüsüne **"Ayarlar…" (⌘,)** eklenir; bağımsız pencere açılır (`NSApp.activate` ile öne gelir).

**Pencere:** 760×560, siyah, sol dikey sekme listesi (mono büyük harf), sağ içerik.

### 5.1 DİL (varsayılan sekme)
- Arama alanı + ~110 dilli kaydırılabilir liste; satır: kod (`EN`), ad (`İngilizce`), seçiliyse `●`
- Hedef dil tek seçim; kaynak dil = Otomatik (varsayılan) veya sabit
- Toggle: **Otomatik ters çevir** (metin zaten hedef dildeyse TR↔EN)
- Üstte son kullanılan 4 dil için hızlı seçim çipleri

### 5.2 GÖRÜNÜM
- Tema seçici: 6 preset, canlı mini panel önizlemesiyle
- Panel genişliği kaydırıcısı (400–640px)
- Yazı boyutu (13 / 15 / 17)
- Toggle'lar: kaynak metni göster, dil etiketini göster, `⌘` rozetini göster

### 5.3 DAVRANIŞ
- Tetikleyici: ⌘+sürükle (varsayılan) / çift ⌘ / özel kısayol kaydedici
- Toggle: çeviriyi otomatik panoya kopyala
- Toggle: Esc ile kapat (varsayılan açık)
- Toggle: açılışta başlat (`SMAppService`)
- Dipnot: seçili metin çeviri servisine gönderilir

### 5.4 HAKKINDA
- Sürüm, erişilebilirlik izni durumu + "Sistem Ayarlarını aç"
- "Seçimi test et" butonu: izin çalışıyor mu canlı kontrol

**Kural:** ayar değişikliği anında uygulanır (Kaydet butonu yok). Pencere kapanınca açık panel yeni temayı kullanır.

---

## 6. Kod tarafındaki değişiklikler

| Dosya | İçerik |
|---|---|
| `Sources/Theme.swift` (yeni) | `ThemePreset`: arka plan, metin, ikincil, ayırıcı, vurgu, ikincil vurgu, radius (0) |
| `Sources/ThemeStore.swift` (yeni) | Preset listesi + `UserDefaults` kalıcılığı + değişim bildirimi |
| `Sources/LanguageCatalog.swift` (yeni) | Dil kodları + Türkçe adlar; `Resources/languages.json` |
| `Sources/TranslationPanel.swift` (yeniden yazım) | Blur panel → keskin siyah plaka; `NSVisualEffectView` çıkar, `cornerRadius = 0`, mono tipografi |
| `Sources/SettingsWindow.swift` (yeni) | 4 sekmeli ayar penceresi, özel dikey sekme çubuğu |
| `Sources/SettingsModel.swift` (yeni) | Tüm ayarların tek kaynağı |
| `Sources/AppDelegate.swift` | "Ayarlar…" menü öğesi, `⌘,`, tema/ayar değişimini panele yansıtma |
| `build.sh` | `Resources/languages.json` + `AppIcon.icns` kopyalama |
| `tools/make_icon.swift` | Siyah zemin + asit yeşili sembol, 16→1024 `icns` |

---

## 7. İzinler ve ilk çalıştırma

- Erişilebilirlik izni zorunlu (AX okuma + ⌘C simülasyonu). İlk açılışta sistem istemi; menüde "Erişilebilirlik izni ver…".
- Ad-hoc imza yüzünden her yeniden derlemede TCC izni düşebilir → bitmiş sürümde sabit imza veya `/Applications`'a taşıyıp izni bir kez vermek.

## 8. Kenar durumlar

- Seçim yok/boş → hiçbir şey gösterme
- >5000 karakter → çevirme, sessizce geç
- Panel içinde seçim yapmak döngü yaratmaz (global monitör kendi uygulamamızı görmez)
- Ağ hatası → panelde kırmızı hata metni
- Çok satırlı çeviri → 320pt'de kaydırma

---

## 9. Aşamalar

1. **Tema temeli:** `Theme.swift` + `ThemeStore` + panelin keskin siyah hâle getirilmesi (blur ve yuvarlaklık kaldırma, mono tipografi). Tek preset (Acid) ile görsel onay.
2. **Ayar iskeleti:** `SettingsModel` + "Ayarlar…" penceresi, yalnız DİL sekmesi çalışır (hedef dil gerçekten uygulanır).
3. **Görünüm sekmesi:** 6 tema + genişlik/yazı boyutu, canlı önizleme.
4. **Davranış sekmesi:** otomatik kopyala, tetikleyici modu, açılışta başlat.
5. **Cila:** simge (`icns`), ⌘E kısayolu, panelde ⌘ rozeti, izin testi, README.

---

## 10. Kabul kriterleri

- Panel saf siyahtır; hiçbir yerde blur, yuvarlak köşe veya gölge yoktur; 1px hairline dışında süs yoktur.
- Tema değişince açık panel anında (yeniden çeviri yapmadan) yeni renge döner.
- Hedef dil değişince bir sonraki seçim o dile çevrilir; yeniden başlatmada korunur.
- Dil listesi aranabilir, 110+ dil içerir, seçim `●` ile işaretlenir.
- Ayarlar penceresi ⌘, ile açılır, Dock'ta belirmeden öne gelir, kapanınca uygulama menü çubuğunda kalır.

---

## 11. Test planı

- Çeviri: `./test_translate.sh "<metin>"`
- Panel önizleme: `build/Hızlı Çeviri.app/Contents/MacOS/HizliCeviri --demo`
- Uçtan uca: Safari, TextEdit, Notes, PDF Preview'da ⌘-sürükle seçim
- Regresyon: seçim yokken tetiklenmeme, kopyala→pano, Esc/dış tıklama kapatma

## 12. Riskler

- Google gtx resmî olmayan uç nokta → ileride anahtarlı API (DeepL / Google Cloud) veya Apple Translation için `Translator` arkasında protokol bırakılmalı
- TCC izni verilmezse uygulama sessiz kalır (menüde durum göstergesi var)
- Ad-hoc imza + yeniden derleme = izin sıfırlanması

## 13. Sonraki sürüm fikirleri

- Son 10 çeviri geçmişi (yerel)
- Çevrimdışı çeviri (Apple Translation framework)
- Kısayol ile "seçimi çevir" (⌘⇧C gibi)
- Menü çubuğu simgesinde aktif dil kodu

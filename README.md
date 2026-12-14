# Hızlı Çeviri

Menü çubuğunda çalışan macOS çeviri yardımcısı. Herhangi bir uygulamada metni seçin, ⌘'ye basın; çeviri metnin hemen altında açılır.

![Hızlı Çeviri](docs/images/1-hero.png)

## Özellikler

- **Seç + ⌘**, **⌘ + sürükle** veya **⌃⌥T** ile çeviri (hepsi aynı anda çalışabilir)
- **Kelime kelime:** her kelimenin türü ve anlamları açılır kapanır bir bölümde, dil öğrenenler için
- **Sözlük:** tek kelimede isim / fiil / sıfat anlamları
- **Sabitleme:** paneli ekranın bir köşesine iğneleyin, çeviriler hep orada açılsın
- **12 tema:** 7 koyu, 5 açık
- 133 dil, otomatik dil algılama ve TR ↔ EN otomatik ters çevirme

![Kelime kelime](docs/images/2-kelime-kelime.png)
![Temalar](docs/images/3-temalar.png)
![Ayarlar](docs/images/4-ayarlar.png)

## Derleme

```bash
./build.sh            # derler, simgeyi üretir, imzalar ve açar
./build.sh --no-open  # yalnızca derler
```

Gereksinim: macOS 13+, Xcode Komut Satırı Araçları (Apple Silicon).

## Kullanım

| Tetikleyici | Nasıl |
|---|---|
| Seç + ⌘ | Metni seçin, ⌘'ye tek başına basıp bırakın (ayarlardan çift ⌘ yapılabilir) |
| ⌘ + sürükle | ⌘ basılıyken fareyle metin seçin |
| Özel kısayol | Metni seçin, kısayola basın (varsayılan ⌃⌥T, ayarlardan değiştirilebilir) |

Panelde: `[ KOPYALA ]` veya ⌘E kopyalar, Esc ya da dışarı tıklama kapatır.

Ayarlar: menü çubuğu simgesi → **Ayarlar…** (⌘,)
- **DİL:** 133 dil, arama, kaynak dil (otomatik/sabit), otomatik ters çevirme (TR↔EN)
- **GÖRÜNÜM:** 12 tema (koyu + açık), panel genişliği, yazı boyutu, görünür öğeler
- **DAVRANIŞ:** tetikleyiciler, kelime kelime çeviri, panoya otomatik kopyalama, Esc ile kapatma, açılışta başlatma
- **HAKKINDA:** sürüm, erişilebilirlik izni durumu, seçim testi

## İzinler

Seçili metni okumak için **Erişilebilirlik** izni gerekir:
Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik.

Uygulama ad-hoc imzalı olduğu için her yeniden derlemede izin düşebilir. Uygulamayı `/Applications` klasörüne taşıyıp izni bir kez vermek en sorunsuz yoldur.

## Test

```bash
./test_translate.sh "Hello world"                       # çeviri uç noktası
"build/Hızlı Çeviri.app/Contents/MacOS/HizliCeviri" --demo      # panel önizlemesi
"build/Hızlı Çeviri.app/Contents/MacOS/HizliCeviri" --settings  # ayar penceresi
"build/Hızlı Çeviri.app/Contents/MacOS/HizliCeviri" --promo "$PWD/docs/images"  # tanıtım görselleri
```

## Gizlilik

Seçili metin çeviri için Google Translate'in herkese açık uç noktasına gönderilir. Başka hiçbir veri toplanmaz.

# Glint

**Select text, tap ⌘, understand.** Glint is a tiny macOS menu bar translator: select text in any app, tap ⌘, and the translation glints right below your selection. Built for reading foreign text and for language learners who want every word's meaning, not just the sentence.

![Glint](docs/images/1-hero.png)

## Features

- **Instant triggers:** select + ⌘, ⌘ + drag, or a custom shortcut (default ⌃⌥T). All can work together.
- **Word by word:** a collapsible list with every word's part of speech and meanings, made for language learners.
- **Dictionary:** select a single word to see its noun / verb / adjective meanings.
- **Pin the panel:** pin it to a corner of the screen and every translation opens there.
- **12 themes:** 7 dark, 5 light, applied instantly.
- **133 languages:** automatic detection and auto-reverse (TR ↔ EN when the text is already in your target language).
- **English or Turkish interface:** English by default, switchable in Settings → Language.

![Word by word](docs/images/2-word-by-word.png)
![Themes](docs/images/3-themes.png)
![Settings](docs/images/4-settings.png)

## Installation

### Option 1: Download

1. Download `Glint.zip` from the [latest release](https://github.com/a0pia/glint/releases/latest) and unzip it.
2. Move **Glint.app** to your **Applications** folder.
3. Glint is not notarized, so macOS blocks the first launch. Right-click Glint.app, choose **Open**, then **Open** again. Or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Glint.app
   ```
4. Grant **Accessibility** permission when asked (see [Permissions](#permissions)).

### Option 2: Build from source

Requirements: macOS 13+, Apple Silicon, Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/a0pia/glint.git
cd glint
./build.sh             # builds, generates the icon, signs ad-hoc and opens build/Glint.app
./build.sh --no-open   # build only
```

Then move `build/Glint.app` to `/Applications` and grant Accessibility permission.

## Usage

| Trigger | How |
|---|---|
| Select + ⌘ | Select text, then tap ⌘ on its own (can be switched to double ⌘) |
| ⌘ + drag | Hold ⌘ while selecting text with the mouse |
| Shortcut | Select text, press the shortcut (default ⌃⌥T, change it in Settings) |

In the panel: `[ COPY ]` or ⌘E copies, 📌 pins the panel, Esc or clicking outside closes it.

**Settings** (menu bar icon → Settings…, or ⌘,):
- **Language:** interface language, target and source language, 133 languages with search, auto-reverse
- **Appearance:** 12 themes, panel width, font size, visible elements
- **Behavior:** triggers, word by word, copy to clipboard, close with Esc, launch at login
- **About:** version, Accessibility status, selection test

## Permissions

Glint needs **Accessibility** permission to read the selected text:
System Settings → Privacy & Security → Accessibility → enable **Glint**.

After enabling it, quit Glint from the menu bar and open it again. Builds are signed ad-hoc, so macOS may reset the permission every time you rebuild from source. If translations stop appearing, remove Glint from the list, add it again, and restart the app.

## Privacy

Selected text is sent to Google Translate's public endpoint to be translated. Nothing else is collected or stored outside your Mac.

## Development

```bash
./test_translate.sh "Hello world"                      # test the translation endpoint
build/Glint.app/Contents/MacOS/Glint --demo            # preview the panel
build/Glint.app/Contents/MacOS/Glint --settings        # open the settings window
build/Glint.app/Contents/MacOS/Glint --promo "$PWD/docs/images"   # regenerate the images
```

---

## Türkçe

Glint, menü çubuğunda çalışan bir macOS çeviri uygulaması. Herhangi bir uygulamada metni seçip ⌘'ye bastığınızda çeviri seçimin hemen altında açılır. Kelime kelime anlamlar, sözlük, panel sabitleme, 12 tema ve 133 dil desteği vardır. Arayüz varsayılan olarak İngilizcedir; Ayarlar → Language bölümünden Türkçeye geçebilirsiniz. Kurulum için yukarıdaki **Installation** bölümüne bakın.

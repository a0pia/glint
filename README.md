<div align="center">

<img src="docs/images/icon.png" width="128" alt="Glint icon">

# Glint

### Select. Tap ⌘. Understand.

A tiny translator that lives in your Mac's menu bar.<br>
Read anything in any language, and learn it word by word while you do.

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111?logo=apple&logoColor=white)](#installation)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-native-111)](#installation)
[![133 languages](https://img.shields.io/badge/languages-133-CCFF00?labelColor=111)](#features)
[![Swift](https://img.shields.io/badge/Swift-AppKit-F05138?logo=swift&logoColor=white)](Sources)

**[Download](https://github.com/a0pia/glint/releases/latest)** · [Features](#features) · [Installation](#installation) · [How it works](#how-it-works)

<br>

<img src="docs/images/demo.gif" width="860" alt="Selecting a French sentence in a browser, tapping ⌘ and the translation appearing right below it">

</div>

<br>

## Reading in another language shouldn't feel like work

You find an article in French, a paper in German, a thread in Japanese. Normally that means copying, switching apps, pasting, and losing your place.

**With Glint you never leave the page.** Select the text, tap ⌘, and the translation glints right below your selection, exactly where your eyes already are. Tap Esc and it's gone.

<br>

## Features

<table>
<tr>
<td width="50%" valign="top">

### ⚡️ One tap, no copy-paste
Select text in Safari, Chrome, Notes, PDFs, almost anywhere, then tap **⌘**. Prefer something else? Use **⌘ + drag** or your own shortcut (default **⌃⌥T**). All three can work together.

</td>
<td width="50%" valign="top">

### 📖 Learn word by word
One click on **WORD BY WORD** opens every word with its part of speech and meanings. Glint translates the sentence and also shows you how it is built.

</td>
</tr>
<tr>
<td valign="top">

### 📍 Pin it anywhere
Pin the panel to a corner of your screen and every translation lands there. Good for reading long documents side by side.

</td>
<td valign="top">

### 🎨 12 themes
Seven dark and five light themes, from neon **Acid** to soft **Sakura**. Changes apply to the open panel instantly.

</td>
</tr>
<tr>
<td valign="top">

### 🌍 133 languages
Automatic language detection, a searchable list of every language, and **auto-reverse**: text that is already in your language is translated the other way.

</td>
<td valign="top">

### 🪶 Light and quiet
A native Swift and AppKit app with no Dock icon and no account. It stays in the menu bar until you need it.

</td>
</tr>
</table>

<br>

<p align="center">
  <img src="docs/images/2-word-by-word.png" width="49%" alt="Word by word meanings">
  <img src="docs/images/3-themes.png" width="49%" alt="12 themes">
</p>
<p align="center">
  <img src="docs/images/4-settings.png" width="70%" alt="Settings window">
</p>

<br>

## How it works

| | |
|:-:|---|
| **1** | **Select** any text you don't understand |
| **2** | **Tap ⌘** (or ⌘ + drag, or ⌃⌥T) |
| **3** | **Read** the translation right below your selection. Open *Word by word* to learn every word |

**In the panel:** `[ COPY ]` or **⌘E** copies · 📌 pins · **Esc** or a click outside closes it.

<br>

## Installation

### Download (recommended)

1. Download **`Glint.zip`** from the [latest release](https://github.com/a0pia/glint/releases/latest) and unzip it.
2. Drag **Glint.app** into your **Applications** folder.
3. Glint isn't notarized yet, so on first launch **right-click Glint.app → Open → Open**. Or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Glint.app
   ```
4. When asked, allow **Accessibility** access (see below), then quit and reopen Glint.

### Build from source

Requires macOS 13+, Apple Silicon and the Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/a0pia/glint.git
cd glint
./build.sh            # builds, signs ad-hoc and opens build/Glint.app
```

Move `build/Glint.app` to `/Applications` and allow Accessibility access.

### Accessibility permission

Glint needs this one permission to read the text you select:
**System Settings → Privacy & Security → Accessibility → Glint ✓**

> **Tip:** if translations stop appearing after a rebuild, remove Glint from that list, add it again, and restart the app. Ad-hoc signed builds can lose the permission when the binary changes.

<br>

## Settings

Open **Settings…** from the menu bar icon or press **⌘,**.

| Tab | What you can change |
|---|---|
| **Language** | Interface language (English / Türkçe), target and source language, search all 133 languages, auto-reverse |
| **Appearance** | 12 themes, panel width, font size, which parts of the panel are shown |
| **Behavior** | Triggers, word by word, copy to clipboard, close with Esc, launch at login |
| **About** | Version, permission status, and a live selection test |

<br>

## Privacy

The text you select is sent to Google Translate's public endpoint to be translated. That's it. No accounts, no analytics, no history leaves your Mac.

<br>

## For developers

```bash
./test_translate.sh "Bonjour tout le monde"                # test the translation endpoint
build/Glint.app/Contents/MacOS/Glint --demo                # preview the panel
build/Glint.app/Contents/MacOS/Glint --settings            # open settings directly
build/Glint.app/Contents/MacOS/Glint --promo "$PWD/docs/images"   # regenerate images and demo.gif
```

<br>

---

<details>
<summary><b>🇹🇷 Türkçe</b></summary>

<br>

**Glint**, menü çubuğunda yaşayan küçük bir macOS çeviri uygulamasıdır. Herhangi bir uygulamada metni seçip **⌘**'ye bastığınızda çeviri seçimin hemen altında açılır.

- **Kelime kelime:** her kelimenin türü ve anlamları, dil öğrenenler için
- **Sabitleme:** paneli ekranın bir köşesine iğneleyin
- **12 tema**, **133 dil**, otomatik dil algılama
- Arayüz varsayılan olarak İngilizcedir. **Settings → Language → Türkçe** ile değiştirebilirsiniz.

Kurulum için yukarıdaki [Installation](#installation) bölümüne bakın.

</details>

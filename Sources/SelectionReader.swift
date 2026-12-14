import Cocoa

/// Ön plandaki uygulamadan seçili metni okur.
/// Önce Accessibility API denenir; olmazsa ⌘C simüle edilip pano okunur ve eski pano geri yüklenir.
final class SelectionReader {

    var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    @discardableResult
    func requestAccessibility() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func readSelectedText() async -> String? {
        if let text = selectedTextViaAccessibility() {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return await selectedTextViaCopy()
    }

    // MARK: - Seçimin ekrandaki yeri

    /// Seçili metnin ekran dikdörtgeni (Cocoa koordinatları, sol alt köken).
    /// Uygulama erişilebilirlik üzerinden vermiyorsa nil.
    func selectionRect() -> NSRect? {
        guard AXIsProcessTrusted() else { return nil }
        let systemWide = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let rawElement = focused,
              CFGetTypeID(rawElement) == AXUIElementGetTypeID() else { return nil }
        let element = unsafeBitCast(rawElement, to: AXUIElement.self)

        var rangeValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeValue) == .success,
              let range = rangeValue else { return nil }

        var boundsValue: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString,
                                                         range, &boundsValue) == .success,
              let raw = boundsValue, CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }

        var rect = CGRect.zero
        guard AXValueGetValue(unsafeBitCast(raw, to: AXValue.self), .cgRect, &rect),
              rect.width > 1, rect.height > 1 else { return nil }

        // AX: sol üst köken, ana ekrana göre → Cocoa: sol alt köken.
        guard let primary = NSScreen.screens.first else { return nil }
        let cocoa = NSRect(x: rect.minX, y: primary.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        // Saçma değer döndüren uygulamalara karşı: dikdörtgen bir ekranda olmalı.
        guard NSScreen.screens.contains(where: { $0.frame.intersects(cocoa) }) else { return nil }
        return cocoa
    }

    // MARK: - Accessibility

    private func selectedTextViaAccessibility() -> String? {
        guard AXIsProcessTrusted() else { return nil }

        let systemWide = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let rawElement = focused,
              CFGetTypeID(rawElement) == AXUIElementGetTypeID() else {
            return nil
        }

        let element = unsafeBitCast(rawElement, to: AXUIElement.self)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &value) == .success,
              let text = value as? String else {
            return nil
        }
        return text
    }

    // MARK: - Pano üzerinden okuma

    private func selectedTextViaCopy() async -> String? {
        guard AXIsProcessTrusted() else { return nil }

        let pasteboard = NSPasteboard.general
        let snapshot = capture(pasteboard)
        let initialChangeCount = pasteboard.changeCount

        sendCopyShortcut()
        try? await Task.sleep(nanoseconds: 200_000_000)

        guard pasteboard.changeCount != initialChangeCount,
              let text = pasteboard.string(forType: .string) else {
            return nil
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        restore(snapshot, to: pasteboard)

        return trimmed.isEmpty ? nil : trimmed
    }

    private func sendCopyShortcut() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyCode: CGKeyCode = 0x08 // "c"

        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }

    private func capture(_ pasteboard: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        (pasteboard.pasteboardItems ?? []).map { item in
            var contents: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    contents[type] = data
                }
            }
            return contents
        }
    }

    private func restore(_ snapshot: [[NSPasteboard.PasteboardType: Data]], to pasteboard: NSPasteboard) {
        guard !snapshot.isEmpty else { return }
        pasteboard.clearContents()
        let items: [NSPasteboardItem] = snapshot.map { contents in
            let item = NSPasteboardItem()
            for (type, data) in contents {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(items)
    }
}

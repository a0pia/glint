import Cocoa

/// Global olayları dinleyip seçilen tetikleyici hareketini yakalar:
/// ⌘ basılıyken sürükleme, tek/çift ⌘ dokunuşu ve özel kısayol (birlikte çalışabilir).
final class SelectionMonitor {
    /// Her zaman ana thread'de çağrılır.
    var onSelection: (() -> Void)?

    var dragEnabled = true
    var commandTap: CommandTap = .single
    var shortcutEnabled = true
    var shortcut: KeyShortcut = .default

    private var globalMonitor: Any?
    private var mouseDownPoint: NSPoint?
    private var commandWasDown = false
    private var lastTrigger = Date.distantPast

    // Çift ⌘ algılama
    private var commandDownAt: Date?
    private var lastCommandTap = Date.distantPast
    private var otherKeyDuringCommand = false

    func start() {
        guard globalMonitor == nil else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp, .flagsChanged, .keyDown]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            guard let self else { return }
            DispatchQueue.main.async { self.handle(event) }
        }
    }

    func stop() {
        if let monitor = globalMonitor { NSEvent.removeMonitor(monitor) }
        globalMonitor = nil
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            mouseDownPoint = NSEvent.mouseLocation
            commandWasDown = NSEvent.modifierFlags.contains(.command)
            otherKeyDuringCommand = true

        case .leftMouseUp:
            guard dragEnabled, let start = mouseDownPoint else { mouseDownPoint = nil; return }
            mouseDownPoint = nil
            let end = NSEvent.mouseLocation
            let moved = hypot(end.x - start.x, end.y - start.y)
            let commandHeld = commandWasDown || NSEvent.modifierFlags.contains(.command)
            guard commandHeld, moved > 3 else { return }
            // Uygulamanın seçimi tamamlaması için kısa bir bekleme.
            fire(after: 0.08)

        case .flagsChanged:
            guard commandTap != .off else { return }
            let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
            if flags == .command {
                commandDownAt = Date()
                otherKeyDuringCommand = false
            } else if flags.isEmpty, let down = commandDownAt {
                commandDownAt = nil
                // Kısa, tek başına bir ⌘ dokunuşu mu?
                guard !otherKeyDuringCommand, Date().timeIntervalSince(down) < 0.3 else { return }
                if commandTap == .single {
                    fire(after: 0.05)
                    return
                }
                let now = Date()
                if now.timeIntervalSince(lastCommandTap) < 0.4 {
                    lastCommandTap = .distantPast
                    // Kullanıcı ⌘'yi bıraktıktan sonra ⌘C simülasyonu güvenle çalışsın.
                    fire(after: 0.05)
                } else {
                    lastCommandTap = now
                }
            } else {
                otherKeyDuringCommand = true
                commandDownAt = nil
            }

        case .keyDown:
            otherKeyDuringCommand = true
            lastCommandTap = .distantPast
            if shortcutEnabled, shortcut.matches(event), !event.isARepeat {
                // Kısayol tuşları bırakılsın ki ⌘C simülasyonu temiz gitsin.
                fire(after: 0.25)
            }

        default:
            break
        }
    }

    private func fire(after delay: TimeInterval) {
        // Aynı seçim için birden fazla tetiklenmeyi engelle.
        let now = Date()
        guard now.timeIntervalSince(lastTrigger) > 0.3 else { return }
        lastTrigger = now
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.onSelection?()
        }
    }
}

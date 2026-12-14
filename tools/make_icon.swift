import AppKit
import Foundation

// Uygulama simgesini SF Symbol'den üretir: swift tools/make_icon.swift <çıktı.png>
// build.sh bu PNG'den 16→1024 boyutlarında AppIcon.icns üretir.

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png"
let size = 1024.0

let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                           pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let context = NSGraphicsContext.current!.cgContext

// macOS tarzı yuvarlatılmış kare arka plan.
let rect = NSRect(x: 0, y: 0, width: size, height: size)
let inset = size * 0.085
let background = rect.insetBy(dx: inset, dy: inset)
let radius = background.width * 0.2237

let path = NSBezierPath(roundedRect: background, xRadius: radius, yRadius: radius)
path.addClip()

// Koyu zemin + ince beyaz kenarlık (panelle aynı dil).
NSColor(srgbRed: 0.078, green: 0.078, blue: 0.078, alpha: 1).setFill()
background.fill()
let border = NSBezierPath(roundedRect: background.insetBy(dx: 6, dy: 6), xRadius: radius - 6, yRadius: radius - 6)
border.lineWidth = 12
NSColor.white.withAlphaComponent(0.55).setStroke()
border.stroke()

NSGraphicsContext.restoreGraphicsState()

// Sembol.
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let configuration = NSImage.SymbolConfiguration(pointSize: size * 0.38, weight: .semibold)
if let symbol = NSImage(systemSymbolName: "character.book.closed.fill",
                        accessibilityDescription: nil)?
    .withSymbolConfiguration(configuration) {

    let tinted = NSImage(size: symbol.size)
    tinted.lockFocus()
    NSColor.white.setFill()
    NSRect(origin: .zero, size: symbol.size).fill()
    symbol.draw(in: NSRect(origin: .zero, size: symbol.size),
                from: .zero, operation: .destinationIn, fraction: 1)
    tinted.unlockFocus()

    let target = NSRect(x: (size - symbol.size.width * 0.92) / 2,
                        y: (size - symbol.size.height * 0.92) / 2,
                        width: symbol.size.width * 0.92,
                        height: symbol.size.height * 0.92)
    tinted.draw(in: target, from: .zero, operation: .sourceOver, fraction: 1)
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write(Data("PNG üretilemedi\n".utf8))
    exit(1)
}
try png.write(to: URL(fileURLWithPath: outputPath))
print("Simge yazıldı: \(outputPath)")

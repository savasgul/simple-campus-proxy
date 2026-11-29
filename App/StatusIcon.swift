import Cocoa

/// Menü çubuğu simgesi: solda kep, sağda kısa ad (örn. "ADÜ") ve altında durum noktası
/// (açık: parlak yeşil, kapalı: kırmızı).
func statusImage(on: Bool, label: String) -> NSImage {
    let height: CGFloat = 22
    let capWidth: CGFloat = 18
    let gap: CGFloat = 3
    let font = NSFont.systemFont(ofSize: 9, weight: .bold)
    let text = label as NSString
    let textSize = text.size(withAttributes: [.font: font])
    let size = NSSize(width: capWidth + gap + ceil(textSize.width), height: height)

    let dotColor = on
        ? NSColor(srgbRed: 0.20, green: 0.92, blue: 0.35, alpha: 1)   // parlak yeşil
        : NSColor(srgbRed: 1.00, green: 0.23, blue: 0.19, alpha: 1)   // kırmızı

    let image = NSImage(size: size, flipped: false) { _ in
        // labelColor çizim anında menü çubuğunun açık/koyu görünümüne göre çözülür.
        // Kapalıyken kep ve yazı soluk; nokta her zaman tam renkli.
        let fg = on ? NSColor.labelColor : NSColor.secondaryLabelColor

        // Kep
        let capConfig = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [fg]))
        if let cap = NSImage(systemSymbolName: on ? "graduationcap.fill" : "graduationcap",
                             accessibilityDescription: nil)?.withSymbolConfiguration(capConfig) {
            let r = NSRect(x: (capWidth - cap.size.width) / 2,
                           y: (height - cap.size.height) / 2,
                           width: cap.size.width, height: cap.size.height)
            cap.draw(in: r)
        }

        // Kısa ad (üstte)
        let textX = capWidth + gap
        text.draw(at: NSPoint(x: textX, y: height - textSize.height - 1),
                  withAttributes: [.font: font, .foregroundColor: fg])

        // Durum noktası (yazının altında, ortalı)
        let d: CGFloat = 6
        let dot = NSRect(x: textX + (textSize.width - d) / 2, y: 2, width: d, height: d)
        dotColor.setFill()
        NSBezierPath(ovalIn: dot).fill()
        return true
    }
    image.isTemplate = false
    image.accessibilityDescription = on
        ? String(localized: "\(label) proxy on")
        : String(localized: "\(label) proxy off")
    return image
}

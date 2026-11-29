// Uygulama simgesini (AppIcon.icns) vektörel olarak çizer.
// Kullanım: swift Support/make-icon.swift Support/AppIcon.icns
// Not: SF Symbols lisansı uygulama simgesinde kullanıma izin vermediği için kep elle çizilir.

import AppKit

func drawIcon(in ctx: CGContext) {
    // 1024×1024 tasarım alanı, macOS simge ızgarası: 824×824 yuvarlatılmış kare.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Gölge + degrade zemin
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28,
                  color: CGColor(gray: 0, alpha: 0.35))
    ctx.addPath(tilePath)
    ctx.setFillColor(CGColor(srgbRed: 0.16, green: 0.23, blue: 0.62, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: [CGColor(srgbRed: 0.29, green: 0.42, blue: 0.93, alpha: 1),
                                       CGColor(srgbRed: 0.12, green: 0.17, blue: 0.50, alpha: 1)] as CFArray,
                              locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    ctx.restoreGState()

    let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    let shade = CGColor(srgbRed: 0.85, green: 0.88, blue: 0.96, alpha: 1)
    let gold  = CGColor(srgbRed: 1.00, green: 0.79, blue: 0.25, alpha: 1)

    // Kep gövdesi (tahtanın altında kalan kısım)
    let body = CGMutablePath()
    body.move(to: CGPoint(x: 335, y: 560))
    body.addLine(to: CGPoint(x: 335, y: 425))
    body.addCurve(to: CGPoint(x: 689, y: 425),
                  control1: CGPoint(x: 400, y: 345), control2: CGPoint(x: 624, y: 345))
    body.addLine(to: CGPoint(x: 689, y: 560))
    body.closeSubpath()
    ctx.addPath(body)
    ctx.setFillColor(shade)
    ctx.fillPath()

    // Tahta (eşkenar dörtgen)
    let board = CGMutablePath()
    board.move(to: CGPoint(x: 200, y: 610))
    board.addLine(to: CGPoint(x: 512, y: 745))
    board.addLine(to: CGPoint(x: 824, y: 610))
    board.addLine(to: CGPoint(x: 512, y: 475))
    board.closeSubpath()
    ctx.addPath(board)
    ctx.setFillColor(white)
    ctx.fillPath()

    // Püskül
    ctx.setStrokeColor(gold)
    ctx.setLineWidth(16)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: 512, y: 610))
    ctx.addLine(to: CGPoint(x: 290, y: 585))
    ctx.addLine(to: CGPoint(x: 290, y: 440))
    ctx.strokePath()
    ctx.setFillColor(gold)
    ctx.addPath(CGPath(roundedRect: CGRect(x: 268, y: 360, width: 44, height: 92),
                       cornerWidth: 14, cornerHeight: 14, transform: nil))
    ctx.fillPath()
    ctx.fillEllipse(in: CGRect(x: 494, y: 592, width: 36, height: 36))

    // Durum noktası (yeşil = bağlı)
    let dot = CGRect(x: 610, y: 190, width: 170, height: 170)
    ctx.setFillColor(white)
    ctx.fillEllipse(in: dot.insetBy(dx: -16, dy: -16))
    ctx.setFillColor(CGColor(srgbRed: 0.20, green: 0.85, blue: 0.35, alpha: 1))
    ctx.fillEllipse(in: dot)
}

func png(size px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let g = NSGraphicsContext(bitmapImageRep: rep)!
    let ctx = g.cgContext
    ctx.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    drawIcon(in: ctx)
    g.flushGraphics()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! png(size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! png(size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
if CommandLine.arguments.count > 2 {   // isteğe bağlı önizleme PNG'si
    try! png(size: 1024).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", out.path]
try! p.run(); p.waitUntilExit()
print(p.terminationStatus == 0 ? "Oluşturuldu: \(out.path)" : "iconutil hatası")

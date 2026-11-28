// Generates assets/AppIcon.icns. Run: swift make-icon.swift
import AppKit

func render(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // macOS icon grid: 824/1024 squircle centred on the canvas.
    let body = NSRect(x: s * 100 / 1024, y: s * 100 / 1024, width: s * 824 / 1024, height: s * 824 / 1024)
    let path = NSBezierPath(roundedRect: body, xRadius: body.width * 0.225, yRadius: body.width * 0.225)
    NSGraphicsContext.current?.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = s * 0.02; shadow.shadowOffset = NSSize(width: 0, height: -s * 0.01)
    shadow.set()
    NSColor.black.setFill(); path.fill()
    NSGraphicsContext.current?.restoreGraphicsState()
    NSGradient(starting: NSColor(red: 0.36, green: 0.84, blue: 0.48, alpha: 1),
               ending: NSColor(red: 0.05, green: 0.48, blue: 0.30, alpha: 1))!.draw(in: path, angle: -90)

    // Running figure.
    if let sym = NSImage(systemSymbolName: "figure.run", accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: s * 0.4, weight: .semibold).applying(.init(paletteColors: [.white]))) {
        let w = sym.size.width, h = sym.size.height
        let r = NSRect(x: (s - w) / 2, y: (s - h) / 2 + s * 0.11, width: w, height: h)
        sym.draw(in: r)
    }
    let font = NSFont.systemFont(ofSize: s * 0.17, weight: .heavy)
    let rounded = NSFont(descriptor: font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor, size: s * 0.17) ?? font
    let text = NSAttributedString(string: "rtk", attributes: [.font: rounded, .foregroundColor: NSColor.white, .kern: s * 0.008])
    let ts = text.size()
    text.draw(at: NSPoint(x: (s - ts.width) / 2, y: s * 0.215))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let dir = "build/AppIcon.iconset"
try? FileManager.default.removeItem(atPath: dir)
try! FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
                   ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    try! render(px).write(to: URL(fileURLWithPath: "\(dir)/icon_\(name).png"))
}
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", dir, "-o", "assets/AppIcon.icns"]; try! p.run(); p.waitUntilExit()
try? Data(contentsOf: URL(fileURLWithPath: "\(dir)/icon_512x512@2x.png")).write(to: URL(fileURLWithPath: "build/AppIcon-preview.png"))

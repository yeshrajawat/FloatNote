// Draws AppIcon.icns: swift icon.swift
import AppKit
func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: NSColor(srgbRed: 0.22, green: 0.24, blue: 0.30, alpha: 1),
               ending: NSColor(srgbRed: 0.09, green: 0.10, blue: 0.14, alpha: 1))!.draw(in: tile, angle: -90)
    // Same red and blue ring as the floating button.
    c.saveGState()
    c.addEllipse(in: CGRect(x: 262, y: 262, width: 500, height: 500))
    c.setLineWidth(44)
    c.replacePathWithStrokedPath()
    c.clip()
    NSGradient(colors: [NSColor(srgbRed: 1, green: 0.15, blue: 0.20, alpha: 1), NSColor(srgbRed: 0.10, green: 0.40, blue: 1, alpha: 1)])!
        .draw(in: NSRect(x: 230, y: 230, width: 564, height: 564), angle: 45)
    c.restoreGState()
    let config = NSImage.SymbolConfiguration(pointSize: 240, weight: .regular).applying(.init(paletteColors: [.white]))
    let pencil = NSImage(systemSymbolName: "pencil", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    pencil.draw(in: NSRect(x: 512 - pencil.size.width / 2, y: 512 - pencil.size.height / 2, width: pencil.size.width, height: pencil.size.height))
    return rep.representation(using: .png, properties: [:])!
}
let set = FileManager.default.temporaryDirectory.appendingPathComponent("FloatNote-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
    try draw(s).write(to: set.appendingPathComponent("icon_\(s)x\(s).png"))
    try draw(s * 2).write(to: set.appendingPathComponent("icon_\(s)x\(s)@2x.png"))
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set.path, "-o", "AppIcon.icns"]
try p.run(); p.waitUntilExit()
try FileManager.default.removeItem(at: set)
exit(p.terminationStatus)

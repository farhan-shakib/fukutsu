// Draws the app icon into an .iconset folder: 不屈 in white on cardinal, with a soft tick running off the right edge.
import AppKit
let tile = NSColor(srgbRed: 196 / 255, green: 30 / 255, blue: 58 / 255, alpha: 1), mark = "#FFFFFF"
let out = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.removeItem(at: out)
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
// TaskAlt from @mui/icons-material (MIT), as in the menu bar.
let svg = """
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 24 24"><path fill="\(mark)" d="M22 5.18 10.59 16.6l-4.24-4.24 1.41-1.41 2.83 2.83 10-10zm-2.21 5.04c.13.57.21 1.17.21 1.78 0 4.42-3.58 8-8 8s-8-3.58-8-8 3.58-8 8-8c1.58 0 3.04.46 4.28 1.25l1.44-1.44C16.1 2.67 14.13 2 12 2 6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10c0-1.19-.22-2.33-.6-3.39z"/></svg>
"""
let tick = NSImage(data: Data(svg.utf8))!
/// Draws a character as an outline that fits `box`.
func kanji(_ c: String, in box: NSRect) {
    let font = NSFont(name: "HiraginoSans-W7", size: 500)! as CTFont   // comes with macOS
    var units = Array(c.utf16), glyphs = [CGGlyph](repeating: 0, count: units.count)
    CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count)
    let path = CTFontCreatePathForGlyph(font, glyphs[0], nil)!, ink = path.boundingBoxOfPath
    let k = min(box.width / ink.width, box.height / ink.height)
    let cg = NSGraphicsContext.current!.cgContext
    cg.saveGState()
    cg.translateBy(x: box.midX - ink.midX * k, y: box.midY - ink.midY * k)
    cg.scaleBy(x: k, y: k)
    cg.addPath(path); cg.setFillColor(.white); cg.fillPath()
    cg.restoreGState()
}
func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024
    let shape = NSBezierPath(roundedRect: NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s), xRadius: 185 * s, yRadius: 185 * s)
    // A soft shadow and a faint edge.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 28 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.set()
    tile.setFill(); shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSColor.black.withAlphaComponent(0.1).setStroke()
    shape.lineWidth = max(1, 4 * s); shape.stroke()
    // From here on, in 1024ths of the icon.
    NSGraphicsContext.current!.cgContext.scaleBy(x: s, y: s)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185).addClip()
    tick.draw(in: NSRect(x: 298, y: 178, width: 1032, height: 1032), from: .zero, operation: .sourceOver, fraction: 0.28)
    NSGraphicsContext.restoreGraphicsState()
    kanji("不", in: NSRect(x: 170, y: 528, width: 380, height: 310))
    kanji("屈", in: NSRect(x: 170, y: 183, width: 380, height: 320))
    return rep.representation(using: .png, properties: [:])!
}
// Nothing below 64 pixels: macOS puts such small pictures on a gray plate, but shrinks the larger ones cleanly.
try draw(64).write(to: out.appendingPathComponent("icon_32x32@2x.png"))
for n in [128, 256, 512] {
    try draw(n).write(to: out.appendingPathComponent("icon_\(n)x\(n).png"))
    try draw(n * 2).write(to: out.appendingPathComponent("icon_\(n)x\(n)@2x.png"))
}

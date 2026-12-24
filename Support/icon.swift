// Draws the app icon into an .iconset folder: a pile of cards, the front one ticked, in white on cardinal.
import AppKit
let out = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.removeItem(at: out)
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let cardinal = NSColor(srgbRed: 196 / 255, green: 30 / 255, blue: 58 / 255, alpha: 1)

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
    cardinal.setFill(); shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSColor.black.withAlphaComponent(0.1).setStroke()
    shape.lineWidth = max(1, 4 * s); shape.stroke()

    // From here on the tile is 232 units wide, with y pointing down.
    let cg = NSGraphicsContext.current!.cgContext
    cg.translateBy(x: 100 * s, y: 924 * s)
    cg.scaleBy(x: 824 / 232 * s, y: -824 / 232 * s)
    func card(_ r: NSRect, _ radius: CGFloat, _ color: NSColor) {
        color.setFill(); NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).fill()
    }
    card(NSRect(x: 70, y: 43, width: 92, height: 22), 10, cardinal.blended(withFraction: 0.48, of: .white)!)
    card(NSRect(x: 56, y: 74, width: 120, height: 50), 14, cardinal.blended(withFraction: 0.74, of: .white)!)
    card(NSRect(x: 41, y: 97, width: 150, height: 96), 16, .white)
    cg.setStrokeColor(cardinal.cgColor); cg.setLineWidth(14); cg.setLineCap(.round); cg.setLineJoin(.round)
    cg.addLines(between: [CGPoint(x: 86, y: 144), CGPoint(x: 109, y: 167), CGPoint(x: 148, y: 123)]); cg.strokePath()
    return rep.representation(using: .png, properties: [:])!
}
// Nothing below 64 pixels: macOS puts such small pictures on a gray plate, but shrinks the larger ones cleanly.
try draw(64).write(to: out.appendingPathComponent("icon_32x32@2x.png"))
for n in [128, 256, 512] {
    try draw(n).write(to: out.appendingPathComponent("icon_\(n)x\(n).png"))
    try draw(n * 2).write(to: out.appendingPathComponent("icon_\(n)x\(n)@2x.png"))
}

import SwiftUI

extension Font {
    /// The typeface of the logo, Hiragino Sans, which comes with macOS.
    static func logo(_ size: CGFloat) -> Font { .custom("HiraginoSans-W7", size: size) }
}

/// The kanji, tick and cropped ring of the logo in one color, for the menu bar.
enum Logo {
    static let menuBar: NSImage = {
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            // In the units of Support/icon.swift, where the kanji are 655 high and start at 170, 183.
            cg.saveGState()
            cg.scaleBy(x: 17 / 670, y: 17 / 670)
            cg.translateBy(x: -168, y: -156)
            kanji("不", in: NSRect(x: 170, y: 528, width: 380, height: 310), cg)
            kanji("屈", in: NSRect(x: 170, y: 183, width: 380, height: 320), cg)
            // Placed and cropped exactly as in the logo. Behind the kanji the ring is hidden, as in one color
            // its pieces would look like extra strokes; it comes out a hairline from their edge.
            NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185).addClip()
            cg.clip(to: CGRect(x: 566, y: 100, width: 358, height: 824))
            MuiIcon.taskAlt.draw(in: NSRect(x: 298, y: 178, width: 1032, height: 1032))
            cg.restoreGState()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Fukutsu"
        return image
    }()

    private static func kanji(_ c: String, in box: NSRect, _ cg: CGContext) {
        guard let font = NSFont(name: "HiraginoSans-W7", size: 500) else { return }
        var units = Array(c.utf16), glyphs = [CGGlyph](repeating: 0, count: units.count)
        CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count)
        guard let path = CTFontCreatePathForGlyph(font, glyphs[0], nil) else { return }
        let ink = path.boundingBoxOfPath, k = min(box.width / ink.width, box.height / ink.height)
        cg.saveGState()
        cg.translateBy(x: box.midX - ink.midX * k, y: box.midY - ink.midY * k)
        cg.scaleBy(x: k, y: k)
        cg.addPath(path); cg.setFillColor(.black); cg.fillPath()
        cg.restoreGState()
    }
}

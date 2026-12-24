import SwiftUI

extension Font {
    /// The typeface of the app's name, Hiragino Sans, which comes with macOS.
    static func logo(_ size: CGFloat) -> Font { .custom("HiraginoSans-W7", size: size) }
}

/// The logo's pile of cards in one color, for the menu bar. The layout matches Support/icon.swift.
enum Logo {
    static let menuBar: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            // In the units of Support/icon.swift, where the cards fill 150 by 150 from 41, 43.
            cg.saveGState()
            cg.translateBy(x: 0.5, y: 0.5)
            cg.scaleBy(x: 17 / 150, y: 17 / 150)
            cg.translateBy(x: -41, y: -43)
            cg.beginTransparencyLayer(auxiliaryInfo: nil)
            func card(_ r: CGRect, _ radius: CGFloat) {
                cg.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)); cg.fillPath()
            }
            cg.setFillColor(.black)
            card(CGRect(x: 70, y: 43, width: 92, height: 18), 9)
            card(CGRect(x: 56, y: 70, width: 120, height: 50), 14)
            // The front card is set off from the one behind by a line, and its tick is cut out.
            cg.setBlendMode(.destinationOut)
            card(CGRect(x: 32, y: 88, width: 168, height: 120), 22)
            cg.setBlendMode(.normal)
            card(CGRect(x: 41, y: 97, width: 150, height: 96), 16)
            cg.setBlendMode(.destinationOut)
            cg.setLineWidth(16); cg.setLineCap(.round); cg.setLineJoin(.round)
            cg.addLines(between: [CGPoint(x: 86, y: 144), CGPoint(x: 109, y: 167), CGPoint(x: 148, y: 123)]); cg.strokePath()
            cg.endTransparencyLayer()
            cg.restoreGState()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Fukutsu"
        return image
    }()
}

import AppKit

enum FlameIcon {
    static let frameCount = 18

    static func countdownText(minutes: Int) -> String {
        let hours = minutes / 60
        return (hours < 10 ? "0" : "") + String(hours) + String(format: ":%02d", minutes % 60)
    }

    static func withCountdown(_ flame: NSImage, label: String) -> NSImage {
        let text = NSAttributedString(string: label, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .semibold),
            .foregroundColor: NSColor.black
        ])
        let width = ceil(text.size().width) + 2
        let image = NSImage(size: NSSize(width: width, height: 22), flipped: false) { _ in
            let iconRect = NSRect(x: (width - 13) / 2, y: 9, width: 13, height: 13)
            flame.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1)
            text.draw(at: NSPoint(x: (width - text.size().width) / 2, y: -1))
            return true
        }
        image.isTemplate = true
        return image
    }

    static func image(frame: Int?) -> NSImage {
        let image = NSImage(size: NSSize(width: 21, height: 21), flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.saveGState()
            defer { ctx.restoreGState() }
            ctx.setLineCap(.round)
            ctx.setStrokeColor(NSColor.black.cgColor)
            func log(_ y1: CGFloat, _ y2: CGFloat, width: CGFloat) {
                ctx.setLineWidth(width)
                ctx.move(to: CGPoint(x: 3.5, y: y1))
                ctx.addLine(to: CGPoint(x: 17.5, y: y2))
                ctx.strokePath()
            }
            log(18.8, 15.8, width: 2.5)
            ctx.setBlendMode(.clear)
            log(15.8, 18.8, width: 3.95)
            ctx.setBlendMode(.normal)
            log(15.8, 18.8, width: 2.5)
            guard let frame else { return true }
            let phase = CGFloat(frame) * 2 * .pi / CGFloat(frameCount)
            let sway = sin(phase) + 0.28 * sin(2 * phase + 0.62)
            let lift = cos(phase + 0.4)
            ctx.translateBy(x: 0.5, y: -0.2)
            // Shear around the base so the flame leans without sliding off the logs.
            let lean = 0.24 * sin(phase)
            ctx.concatenate(CGAffineTransform(a: 1, b: 0, c: -lean, d: 1,
                                              tx: lean * 14.35, ty: 0))
            ctx.move(to: CGPoint(x: 9.9, y: 14.35))
            func curve(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat,
                       _ x: CGFloat, _ y: CGFloat) {
                ctx.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b),
                             control2: CGPoint(x: c, y: d))
            }
            curve(5.6, 14.6, 3.7, 11.6, 5.45, 7.7 + 0.35 * lift)
            curve(5.9, 8.85, 6.55, 9.2, 7.05, 9.32)
            curve(6.35, 6.1, 10.15 + 0.92 * sway, 5.5, 9.55 + 1.05 * sway, 1.4 + 0.58 * lift)
            curve(12.5 + 0.82 * sway, 3.1, 13.85, 6.4, 12.54, 8.25)
            curve(13.7, 8, 14.35, 6.8, 14.28 + 0.37 * sway, 5.99)
            curve(17.55, 9.51, 15.85, 14.57, 9.9, 14.35)
            ctx.closePath()
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }
}

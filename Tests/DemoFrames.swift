import AppKit

// The canvas is generated in memory from the demo app's own content view.
// Never capture the desktop, window title, clipboard or other applications.
enum DemoFrames {
    static func color(_ rgb: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
    static func canvas(_ file: String, _ width: Int, _ height: Int, _ paint: (NSRect) -> Void) {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        paint(NSRect(origin: .zero, size: rep.size))
        NSGraphicsContext.restoreGraphicsState()
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
    }
    static func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ ink: Int,
        _ weight: NSFont.Weight = .semibold) {
        (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color(ink)])
    }
    static func window(_ image: NSImage, _ frame: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        let path = NSBezierPath(roundedRect: frame, xRadius: 17, yRadius: 17)
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width: 0, height: -8)
        shadow.shadowBlurRadius = 21
        shadow.shadowColor = color(0x000b28).withAlphaComponent(0.28)
        shadow.set()
        NSColor.white.setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        image.draw(in: frame)
        NSGraphicsContext.restoreGraphicsState()
    }
    static func step(_ image: NSImage, _ file: String, _ index: Int, _ total: Int, _ caption: String, light: Bool, focus: NSRect?) {
        canvas(file, 1240, 784) { bounds in
            NSGradient(starting: color(light ? 0xDCEEFF : 0x0B1935),
                ending: color(light ? 0xBBE5E3 : 0x17437B))!.draw(in: bounds, angle: -22)
            let accent = light ? 0x135093 : 0x87EDDE
            label(String(format: "%02d", index), 44, 709, 30, accent, .bold)
            label(caption, 113, 704, 36, light ? 0x102545 : 0xFFFFFF)
            for i in 0..<total {
                color(i < index ? accent : (light ? 0x9CBBCB : 0x426492)).setFill()
                let rect = NSRect(x: 1200 - 43 * (total-i), y: 722, width: 35, height: 7)
                NSBezierPath(roundedRect: rect, xRadius: 3.5, yRadius: 3.5).fill()
            }
            window(image, NSRect(x: 40, y: 40, width: 1160, height: 640))
            if let focus {
                let box = focus.offsetBy(dx: 40, dy: 40).insetBy(dx: -1, dy: -1)
                let outline = NSBezierPath(roundedRect: box, xRadius: 7, yRadius: 7)
                outline.lineWidth = 3
                color(light ? 0x116ED9 : 0x70F4DC).setStroke()
                outline.stroke()
            }
        }
    }
    static func social(_ image: NSImage) {
        canvas("social.png", 1280, 640) { bounds in
            NSGradient(starting: color(0x08162D), ending: color(0x12488B))!.draw(in: bounds, angle: -18)
            let icon = NSImage(contentsOfFile: "icon.png")!
            icon.draw(in: NSRect(x: 56, y: 414, width: 132, height: 132))
            label("Pathbar", 62, 303, 83, 0xFFFFFF, .bold)
            label("Dual-pane file manager", 69, 244, 33, 0xD1E6FF)
            label("for macOS", 69, 201, 33, 0xD1E6FF)
            label("Open source   /   Quentin Drack", 69, 99, 22, 0x8DE4DB, .medium)
            window(image, NSRect(x: 491, y: 120, width: 725, height: 400))
        }
    }
}

import AppKit

let out = URL(fileURLWithPath: "Pathbar.iconset")
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
func color(_ n: Int) -> NSColor {
    NSColor(
        srgbRed: CGFloat(n >> 16) / 255, green: CGFloat((n >> 8) & 255) / 255, blue: CGFloat(n & 255) / 255,
        alpha: 1)
}
for base in [16, 32, 128, 256, 512] {
    for dpi in [1, 2] {
        let w = base * dpi
        let image = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: w, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let g = NSGraphicsContext(bitmapImageRep: image)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = g
        g.cgContext.scaleBy(x: CGFloat(w) / 1024, y: CGFloat(w) / 1024)
        func rect(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ radius: CGFloat, _ a: Int, _ b: Int) {
            let path = NSBezierPath(
                roundedRect: NSRect(x: x, y: y, width: width, height: height), xRadius: radius, yRadius: radius)
            NSGradient(starting: color(a), ending: color(b))!.draw(in: path, angle: 90)
        }
        rect(78, 78, 868, 868, 202, 0x0b358d, 0x127de9)
        rect(188, 310, 313, 430, 54, 0x3887ff, 0x9fe5ff)
        rect(188, 288, 648, 387, 54, 0x2382f2, 0x78d5ff)
        rect(188, 265, 648, 338, 59, 0xceeaff, 0xffffff)
        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: 313, y: 497))
        arrow.line(to: NSPoint(x: 384, y: 433))
        arrow.line(to: NSPoint(x: 313, y: 369))
        arrow.lineWidth = 44
        arrow.lineJoinStyle = .round
        arrow.lineCapStyle = .round
        color(0x0864d0).setStroke()
        arrow.stroke()
        rect(448, 410, 262, 46, 22, 0x0669d3, 0x148eff)
        NSGraphicsContext.restoreGraphicsState()
        let suffix = dpi == 2 ? "@2x" : ""
        try image.representation(using: .png, properties: [:])!.write(
            to: out.appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
    }
}

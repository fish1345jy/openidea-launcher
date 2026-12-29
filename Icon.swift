import AppKit
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let bmp = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bmp)
        let transform = NSAffineTransform()
        transform.scale(by: CGFloat(pixels) / 100)
        transform.concat()
        let tile = NSBezierPath(roundedRect: NSRect(x: 6, y: 6, width: 88, height: 88), xRadius: 21, yRadius: 21)
        NSGradient(starting: NSColor(srgbRed: 0.04, green: 0.16, blue: 0.36, alpha: 1),
                   ending: NSColor(srgbRed: 0.19, green: 0.45, blue: 0.95, alpha: 1))!.draw(in: tile, angle: 60)
        let path = NSBezierPath()
        path.move(to: .init(x: 21, y: 67))
        path.curve(to: .init(x: 26, y: 72), controlPoint1: .init(x: 21, y: 70), controlPoint2: .init(x: 23, y: 72))
        path.line(to: .init(x: 42, y: 72))
        path.line(to: .init(x: 50, y: 65))
        path.line(to: .init(x: 75, y: 65))
        path.curve(to: .init(x: 80, y: 60), controlPoint1: .init(x: 78, y: 65), controlPoint2: .init(x: 80, y: 63))
        path.line(to: .init(x: 80, y: 38))
        path.line(to: .init(x: 21, y: 38))
        path.close()
        NSColor(srgbRed: 0.44, green: 0.9, blue: 1, alpha: 1).setFill()
        path.fill()
        NSColor.white.setFill()
        NSBezierPath(roundedRect: NSRect(x: 21, y: 28, width: 59, height: 31), xRadius: 5, yRadius: 5).fill()
        let glass = NSBezierPath(ovalIn: NSRect(x: 43, y: 27, width: 25, height: 25))
        glass.move(to: .init(x: 65, y: 30))
        glass.line(to: .init(x: 76, y: 19))
        glass.lineCapStyle = .round
        glass.lineWidth = 6
        NSColor(srgbRed: 0.06, green: 0.16, blue: 0.36, alpha: 1).setStroke()
        glass.stroke()
        let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try bmp.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}

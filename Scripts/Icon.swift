import AppKit

func rgb(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func drawIcon() {
    let tile = NSBezierPath(roundedRect: NSRect(x: 87, y: 87, width: 850, height: 850), xRadius: 192, yRadius: 192)
    NSGradient(colors: [rgb(0x133260), rgb(0x176b94), rgb(0x32c8c0)])!.draw(in: tile, angle: 60)
    func disc(_ diameter: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: 512 - diameter / 2, y: 512 - diameter / 2, width: diameter, height: diameter))
    }
    let eye = NSBezierPath()
    eye.move(to: .init(x: 167, y: 512))
    eye.curve(to: .init(x: 857, y: 512), controlPoint1: .init(x: 340, y: 798), controlPoint2: .init(x: 684, y: 798))
    eye.curve(to: .init(x: 167, y: 512), controlPoint1: .init(x: 684, y: 226), controlPoint2: .init(x: 340, y: 226))
    eye.close()
    NSColor.white.setFill()
    eye.fill()
    NSGradient(colors: [rgb(0x112447), rgb(0x26507b)])!.draw(in: disc(356), angle: 60)
    rgb(0x43739a).setStroke()
    for d in [216, 254, 292] {
        let ring = disc(CGFloat(d))
        ring.lineWidth = 7
        ring.stroke()
    }
    rgb(0x43ded0).setFill()
    disc(156).fill()
    rgb(0x133260).setFill()
    disc(48).fill()
}

let destination = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let transform = NSAffineTransform()
        transform.scale(by: CGFloat(pixels) / 1024)
        transform.concat()
        drawIcon()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 1 ? "" : "@2x"
        let file = destination.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        try rep.representation(using: .png, properties: [:])!.write(to: file)
    }
}

import AppKit

let target = ".build/AppIcon.iconset"
func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
func panel(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat,
           _ top: Int, _ bottom: Int, _ shadow: CGFloat) {
    let path = NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: radius, yRadius: radius)
    NSGraphicsContext.saveGraphicsState()
    let shade = NSShadow()
    shade.shadowBlurRadius = shadow
    shade.shadowOffset = NSSize(width: 0, height: -shadow * 0.55)
    shade.shadowColor = color(0x002925, 0.38)
    shade.set()
    color(bottom).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(top), ending: color(bottom))!.draw(in: path, angle: -90)
    color(0xffffff, 0.35).setStroke()
    path.lineWidth = 4
    path.stroke()
}
func draw(size: Int) -> Data {
    let bmp = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                              colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bmp)
    let s = CGFloat(size) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: s, y: s)
    panel(100,100,824,824,184,0x4fe6c2,0x008071,32)
    panel(281,424,462,350,70,0xc1ffec,0x5ad6cd,18)
    panel(233,362,558,346,78,0xf4fffd,0x98eade,20)
    panel(192,262,640,380,96,0x164846,0x032b30,32)
    let prompt = NSBezierPath()
    prompt.move(to: NSPoint(x: 320, y: 534))
    prompt.line(to: NSPoint(x: 414, y: 453))
    prompt.line(to: NSPoint(x: 320, y: 371))
    prompt.move(to: NSPoint(x: 486, y: 371))
    prompt.line(to: NSPoint(x: 586, y: 371))
    prompt.lineWidth = 48
    prompt.lineJoinStyle = .round
    prompt.lineCapStyle = .round
    NSColor.white.setStroke()
    prompt.stroke()
    color(0x51f3c5).setFill()
    NSBezierPath(ovalIn: NSRect(x: 662, y: 474, width: 80, height: 80)).fill()
    NSGraphicsContext.restoreGraphicsState()
    return bmp.representation(using: .png, properties: [:])!
}
for width in [16,32,128,256,512] {
    for scale in [1,2] {
        let name = "icon_\(width)x\(width)" + (scale == 2 ? "@2x" : "") + ".png"
        try draw(size: width * scale).write(to: URL(fileURLWithPath: target + "/" + name))
    }
}

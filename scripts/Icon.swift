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
    panel(100,100,824,824,190,0x53edcf,0x08736b,32)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 190, yRadius: 190).addClip()
    color(0xffeb97).setFill()
    NSBezierPath(ovalIn: NSRect(x: 646, y: 649, width: 156, height: 156)).fill()
    func wave(_ base: CGFloat, _ height: CGFloat, _ top: Int, _ bottom: Int) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 60, y: base))
        path.curve(to: NSPoint(x: 965, y: base + height),
                   controlPoint1: NSPoint(x: 410, y: base + 320),
                   controlPoint2: NSPoint(x: 565, y: base - 230 + height))
        path.line(to: NSPoint(x: 965, y: 25))
        path.line(to: NSPoint(x: 60, y: 25))
        path.close()
        NSGradient(starting: color(top), ending: color(bottom))!.draw(in: path, angle: -90)
    }
    wave(451, 89, 0x008d82, 0x005757)
    wave(287, 62, 0x084849, 0x002e3a)
    let play = NSBezierPath()
    play.move(to: NSPoint(x: 364, y: 687))
    play.curve(to: NSPoint(x: 443, y: 733), controlPoint1: NSPoint(x: 364, y: 739), controlPoint2: NSPoint(x: 401, y: 757))
    play.line(to: NSPoint(x: 704, y: 570))
    play.curve(to: NSPoint(x: 704, y: 467), controlPoint1: NSPoint(x: 751, y: 541), controlPoint2: NSPoint(x: 751, y: 496))
    play.line(to: NSPoint(x: 443, y: 305))
    play.curve(to: NSPoint(x: 364, y: 351), controlPoint1: NSPoint(x: 401, y: 280), controlPoint2: NSPoint(x: 364, y: 299))
    play.close()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -14)
    shadow.shadowColor = color(0x003f42, 0.38)
    shadow.set()
    NSColor.white.setFill()
    play.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.restoreGraphicsState()
    return bmp.representation(using: .png, properties: [:])!
}
for width in [16,32,128,256,512] {
    for scale in [1,2] {
        let name = "icon_\(width)x\(width)" + (scale == 2 ? "@2x" : "") + ".png"
        try draw(size: width * scale).write(to: URL(fileURLWithPath: target + "/" + name))
    }
}

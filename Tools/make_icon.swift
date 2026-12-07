import AppKit
import CoreGraphics

// Draws the Globe Meet icon. `inset` > 0 produces the macOS rounded-rect style with transparent margin.
func drawIcon(size: CGFloat, macStyle: Bool) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let s = size / 1024
    ctx.scaleBy(x: s, y: s)
    let space = CGColorSpaceCreateDeviceRGB()

    // Canvas: full bleed for iOS, Apple's 824pt rounded rect for macOS.
    let canvas: CGRect = macStyle ? CGRect(x: 100, y: 100, width: 824, height: 824) : CGRect(x: 0, y: 0, width: 1024, height: 1024)
    let radius: CGFloat = macStyle ? 185 : 0
    let canvasPath = CGPath(roundedRect: canvas, cornerWidth: radius, cornerHeight: radius, transform: nil)

    if macStyle {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: CGColor(gray: 0, alpha: 0.35))
        ctx.addPath(canvasPath); ctx.setFillColor(CGColor(red: 0.05, green: 0.07, blue: 0.2, alpha: 1)); ctx.fillPath()
        ctx.restoreGState()
    }
    ctx.saveGState()
    ctx.addPath(canvasPath); ctx.clip()

    // Night-sky background.
    let bg = CGGradient(colorsSpace: space, colors: [
        CGColor(red: 0.04, green: 0.06, blue: 0.20, alpha: 1),
        CGColor(red: 0.10, green: 0.16, blue: 0.42, alpha: 1),
        CGColor(red: 0.30, green: 0.18, blue: 0.55, alpha: 1)] as CFArray, locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: canvas.minX, y: canvas.minY), end: CGPoint(x: canvas.maxX, y: canvas.maxY), options: [])

    // Stars.
    var seed: UInt64 = 7
    func rand() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1) }
    for _ in 0..<60 {
        let p = CGPoint(x: canvas.minX + rand() * canvas.width, y: canvas.minY + rand() * canvas.height)
        let r = 1.5 + rand() * 3
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.25 + rand() * 0.5))
        ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }

    let center = CGPoint(x: 512, y: 500)
    let globeR: CGFloat = macStyle ? 290 : 340

    // Atmosphere glow.
    let glow = CGGradient(colorsSpace: space, colors: [
        CGColor(red: 0.3, green: 0.85, blue: 1, alpha: 0.55), CGColor(red: 0.3, green: 0.85, blue: 1, alpha: 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: center, startRadius: globeR * 0.95, endCenter: center, endRadius: globeR * 1.3, options: [])

    // Ocean sphere.
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: center.x - globeR, y: center.y - globeR, width: globeR * 2, height: globeR * 2)); ctx.clip()
    let ocean = CGGradient(colorsSpace: space, colors: [
        CGColor(red: 0.45, green: 0.90, blue: 1.0, alpha: 1),
        CGColor(red: 0.10, green: 0.45, blue: 0.85, alpha: 1),
        CGColor(red: 0.03, green: 0.12, blue: 0.40, alpha: 1)] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawRadialGradient(ocean, startCenter: CGPoint(x: center.x - globeR * 0.35, y: center.y + globeR * 0.4), startRadius: 0,
                           endCenter: center, endRadius: globeR * 1.05, options: [.drawsAfterEndLocation])

    // Latitude / longitude grid.
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.28)); ctx.setLineWidth(5)
    for i in -2...2 {
        let y = center.y + CGFloat(i) * globeR * 0.36
        let half = sqrt(max(0, globeR * globeR - pow(y - center.y, 2)))
        ctx.addEllipse(in: CGRect(x: center.x - half, y: y - half * 0.12, width: half * 2, height: half * 0.24))
    }
    for f in [0.0, 0.42, 0.78] {
        let w = globeR * CGFloat(f)
        ctx.addEllipse(in: CGRect(x: center.x - w, y: center.y - globeR, width: w * 2, height: globeR * 2))
    }
    ctx.strokePath()
    ctx.restoreGState()

    // Flight arc from USA (left) to China (right).
    let a = CGPoint(x: center.x - globeR * 0.62, y: center.y + globeR * 0.05)
    let b = CGPoint(x: center.x + globeR * 0.62, y: center.y + globeR * 0.22)
    let control = CGPoint(x: center.x, y: center.y + globeR * 1.05)
    let arc = CGMutablePath(); arc.move(to: a); arc.addQuadCurve(to: b, control: control)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 18, color: CGColor(red: 1, green: 0.6, blue: 0.1, alpha: 0.9))
    ctx.addPath(arc); ctx.setStrokeColor(CGColor(red: 1, green: 0.62, blue: 0.15, alpha: 1)); ctx.setLineWidth(16)
    ctx.setLineCap(.round); ctx.setLineDash(phase: 0, lengths: [34, 22]); ctx.strokePath()
    ctx.restoreGState()
    for (p, color) in [(a, CGColor(red: 0.4, green: 0.95, blue: 1, alpha: 1)), (b, CGColor(red: 1, green: 0.62, blue: 0.15, alpha: 1))] {
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fillEllipse(in: CGRect(x: p.x - 30, y: p.y - 30, width: 60, height: 60))
        ctx.setFillColor(color); ctx.fillEllipse(in: CGRect(x: p.x - 20, y: p.y - 20, width: 40, height: 40))
    }

    // Clock badge, bottom right.
    let cc = CGPoint(x: center.x + globeR * 0.78, y: center.y - globeR * 0.78)
    let cr: CGFloat = globeR * 0.42
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 20, color: CGColor(gray: 0, alpha: 0.5))
    ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fillEllipse(in: CGRect(x: cc.x - cr, y: cc.y - cr, width: cr * 2, height: cr * 2))
    ctx.restoreGState()
    ctx.setStrokeColor(CGColor(red: 1, green: 0.55, blue: 0.1, alpha: 1)); ctx.setLineWidth(cr * 0.14)
    ctx.strokeEllipse(in: CGRect(x: cc.x - cr * 0.86, y: cc.y - cr * 0.86, width: cr * 1.72, height: cr * 1.72))
    ctx.setStrokeColor(CGColor(red: 0.08, green: 0.12, blue: 0.35, alpha: 1)); ctx.setLineCap(.round)
    ctx.setLineWidth(cr * 0.13)
    ctx.move(to: cc); ctx.addLine(to: CGPoint(x: cc.x, y: cc.y + cr * 0.55)); ctx.strokePath()
    ctx.move(to: cc); ctx.addLine(to: CGPoint(x: cc.x + cr * 0.42, y: cc.y - cr * 0.1)); ctx.strokePath()
    ctx.setFillColor(CGColor(red: 1, green: 0.55, blue: 0.1, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: cc.x - cr * 0.1, y: cc.y - cr * 0.1, width: cr * 0.2, height: cr * 0.2))

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let out = CommandLine.arguments[1]
func write(_ rep: NSBitmapImageRep, _ name: String) {
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out).appendingPathComponent(name))
}
write(drawIcon(size: 1024, macStyle: false), "AppIcon-iOS-1024.png")
for px in [16, 32, 64, 128, 256, 512, 1024] {
    write(drawIcon(size: CGFloat(px), macStyle: true), "AppIcon-mac-\(px).png")
}

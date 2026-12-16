import AppKit
import CoreGraphics

// Draws the app icon: a satellite globe with city pins and a clock badge. Usage is at the bottom.
// The world image is NASA's public-domain "Land Ocean Ice" Blue Marble map (Tools/BlueMarble/world.jpg).

/// The equirectangular world map, as RGBA bytes, for sampling the globe's surface.
struct WorldMap {
    let width: Int
    let height: Int
    let pixels: [UInt8]

    init(path: String) {
        guard let image = NSImage(contentsOfFile: path),
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            fatalError("Couldn't read the world map at \(path)")
        }
        width = cg.width
        height = cg.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let ctx = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        pixels = bytes
    }

    /// Bilinear sample at a latitude and longitude in degrees; returns RGB in 0...1.
    func color(lat: Double, lon: Double) -> (Double, Double, Double) {
        let u = ((lon + 180) / 360).truncatingRemainder(dividingBy: 1)
        let fx = (u < 0 ? u + 1 : u) * Double(width) - 0.5
        let fy = (90 - lat) / 180 * Double(height) - 0.5
        let x0 = Int(floor(fx)), y0 = Int(floor(fy))
        let tx = fx - Double(x0), ty = fy - Double(y0)
        func px(_ x: Int, _ y: Int) -> (Double, Double, Double) {
            let xx = (x % width + width) % width, yy = min(max(y, 0), height - 1)
            let i = (yy * width + xx) * 4
            return (Double(pixels[i]) / 255, Double(pixels[i + 1]) / 255, Double(pixels[i + 2]) / 255)
        }
        let a = px(x0, y0), b = px(x0 + 1, y0), c = px(x0, y0 + 1), d = px(x0 + 1, y0 + 1)
        func mix(_ p: Double, _ q: Double, _ r: Double, _ s: Double) -> Double {
            (p * (1 - tx) + q * tx) * (1 - ty) + (r * (1 - tx) + s * tx) * ty
        }
        return (mix(a.0, b.0, c.0, d.0), mix(a.1, b.1, c.1, d.1), mix(a.2, b.2, c.2, d.2))
    }
}

/// A city pin; the first city in a design is the hub the dashed paths start from, like the app's globe.
struct City {
    let lat: Double
    let lon: Double
    let color: CGColor
}

let cyan = CGColor(red: 0.2, green: 0.85, blue: 1, alpha: 1)
let orange = CGColor(red: 1, green: 0.58, blue: 0.0, alpha: 1)
let pink = CGColor(red: 1, green: 0.3, blue: 0.55, alpha: 1)
let london = (lat: 51.51, lon: -0.13), paris = (lat: 48.86, lon: 2.35), athens = (lat: 37.98, lon: 23.73)
let newYork = (lat: 40.71, lon: -74.01), dubai = (lat: 25.2, lon: 55.27), berlin = (lat: 52.52, lon: 13.4)

/// One icon design: where the globe faces, its size and position, the pins, and whether the clock badge shows.
struct Design {
    var viewLat: Double
    var viewLon: Double
    /// Multiplies the standard globe size; above 1 the globe runs off the bottom of the icon.
    var scale: Double = 1
    var centerY: Double = 500
    var cities: [City] = []
    var showsClock = true
}

/// The designs to choose from; `design` is the one being drawn.
let designs: [Design] = [
    // 1. Europe in the middle, a flight from New York to London.
    Design(viewLat: 44, viewLon: -8, cities: [City(lat: london.lat, lon: london.lon, color: cyan),
                                              City(lat: newYork.lat, lon: newYork.lon, color: orange)]),
    // 2. Europe and the Middle East, Paris to Dubai.
    Design(viewLat: 40, viewLon: 22, cities: [City(lat: paris.lat, lon: paris.lon, color: cyan),
                                              City(lat: dubai.lat, lon: dubai.lon, color: orange)]),
    // 3. A big close-up of Europe rising from the bottom, London to Athens, no clock.
    Design(viewLat: 47, viewLon: 12, scale: 1.45, centerY: 360,
           cities: [City(lat: london.lat, lon: london.lon, color: cyan),
                    City(lat: athens.lat, lon: athens.lon, color: orange)],
           showsClock: false),
    // 4. Three cities like the app with an added place: Berlin to New York and to Dubai.
    Design(viewLat: 42, viewLon: 2, cities: [City(lat: berlin.lat, lon: berlin.lon, color: cyan),
                                             City(lat: newYork.lat, lon: newYork.lon, color: orange),
                                             City(lat: dubai.lat, lon: dubai.lon, color: pink)]),
    // 5. Just Europe, no pins or clock. This is the app's icon.
    Design(viewLat: 46, viewLon: 14, showsClock: false),
]

var design = designs[0]
var viewLat: Double { design.viewLat }
var viewLon: Double { design.viewLon }

/// Orthographic projection of a point at `altitude` × the globe's radius; `z` < 0 means it's behind the globe.
func project(lat: Double, lon: Double, altitude: Double = 1) -> (x: Double, y: Double, z: Double) {
    let φ = lat * .pi / 180, λ = (lon - viewLon) * .pi / 180, φ0 = viewLat * .pi / 180
    let x = cos(φ) * sin(λ)
    let y = cos(φ0) * sin(φ) - sin(φ0) * cos(φ) * cos(λ)
    let z = sin(φ0) * sin(φ) + cos(φ0) * cos(φ) * cos(λ)
    return (x * altitude, y * altitude, z * altitude)
}

/// Renders the satellite globe as a 1024×1024 image (transparent outside the sphere).
func renderGlobe(map: WorldMap, center: CGPoint, radius: Double) -> CGImage {
    let size = 1024
    var bytes = [UInt8](repeating: 0, count: size * size * 4)
    let φ0 = viewLat * .pi / 180
    // Light from the upper left, a little in front.
    let light = { () -> (Double, Double, Double) in
        let v = (-0.55, 0.5, 0.67); let l = sqrt(v.0 * v.0 + v.1 * v.1 + v.2 * v.2); return (v.0 / l, v.1 / l, v.2 / l)
    }()
    for row in 0..<size {
        for col in 0..<size {
            // Image rows run top to bottom; the icon's y axis points up.
            let x = (Double(col) + 0.5 - center.x) / radius
            let y = (Double(size - row) - 0.5 - center.y) / radius
            let ρ = sqrt(x * x + y * y)
            // Soft one-pixel edge so the rim isn't jagged.
            let coverage = min(max((1 - ρ) * radius + 0.5, 0), 1)
            guard coverage > 0 else { continue }
            let z = sqrt(max(0, 1 - min(ρ, 1) * min(ρ, 1)))
            let c = asin(min(ρ, 1))
            let lat = ρ == 0 ? viewLat : asin(cos(c) * sin(φ0) + y * sin(c) * cos(φ0) / ρ) * 180 / .pi
            let lon = viewLon + (ρ == 0 ? 0 : atan2(x * sin(c), ρ * cos(c) * cos(φ0) - y * sin(c) * sin(φ0)) * 180 / .pi)
            var (r, g, b) = map.color(lat: lat, lon: lon)
            // Daylight shading, never fully dark, like the app's lit globe.
            let lambert = max(0, x * light.0 + y * light.1 + z * light.2)
            let shade = 0.5 + 0.85 * lambert
            r *= shade; g *= shade; b *= shade
            // Blue atmosphere haze toward the rim.
            let haze = pow(1 - z, 2.2) * 0.75
            r = r * (1 - haze) + 0.35 * haze
            g = g * (1 - haze) + 0.7 * haze
            b = b * (1 - haze) + 1.0 * haze
            let i = (row * size + col) * 4
            bytes[i] = UInt8(min(max(r, 0), 1) * 255 * coverage)
            bytes[i + 1] = UInt8(min(max(g, 0), 1) * 255 * coverage)
            bytes[i + 2] = UInt8(min(max(b, 0), 1) * 255 * coverage)
            bytes[i + 3] = UInt8(255 * coverage)
        }
    }
    let ctx = CGContext(data: &bytes, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    return ctx.makeImage()!
}

// Draws the Globe Meet icon. `macStyle` produces the macOS rounded-rect style with transparent margin.
func drawIcon(size: CGFloat, macStyle: Bool, globe: CGImage) -> NSBitmapImageRep {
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

    // Deep-space background, close to the app's black backdrop.
    let bg = CGGradient(colorsSpace: space, colors: [
        CGColor(red: 0.01, green: 0.02, blue: 0.06, alpha: 1),
        CGColor(red: 0.03, green: 0.06, blue: 0.16, alpha: 1),
        CGColor(red: 0.06, green: 0.08, blue: 0.24, alpha: 1)] as CFArray, locations: [0, 0.6, 1])!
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

    let baseR: CGFloat = macStyle ? 290 : 340
    let center = CGPoint(x: 512, y: design.centerY)
    let globeR = baseR * design.scale

    // Atmosphere glow.
    let glow = CGGradient(colorsSpace: space, colors: [
        CGColor(red: 0.35, green: 0.7, blue: 1, alpha: 0.5), CGColor(red: 0.35, green: 0.7, blue: 1, alpha: 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: center, startRadius: globeR * 0.97, endCenter: center, endRadius: globeR * 1.22, options: [])

    // The satellite globe.
    ctx.interpolationQuality = .high
    ctx.draw(globe, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))

    // The pins, joined from the first city to each other one by dashed great-circle paths
    // lifted a little above the surface like flights.
    func unit(_ p: City) -> (Double, Double, Double) {
        let φ = p.lat * .pi / 180, λ = p.lon * .pi / 180
        return (cos(φ) * cos(λ), cos(φ) * sin(λ), sin(φ))
    }
    func point(lat: Double, lon: Double, altitude: Double = 1) -> CGPoint {
        let v = project(lat: lat, lon: lon, altitude: altitude)
        return CGPoint(x: center.x + v.x * globeR, y: center.y + v.y * globeR)
    }
    if let hub = design.cities.first {
        for city in design.cities.dropFirst() {
            let u = unit(hub), v = unit(city)
            let angle = acos(u.0 * v.0 + u.1 * v.1 + u.2 * v.2)
            let arc = CGMutablePath()
            for step in 0...120 {
                let t = Double(step) / 120
                let wa = sin((1 - t) * angle) / sin(angle), wb = sin(t * angle) / sin(angle)
                let w = (wa * u.0 + wb * v.0, wa * u.1 + wb * v.1, wa * u.2 + wb * v.2)
                let p = point(lat: asin(w.2) * 180 / .pi, lon: atan2(w.1, w.0) * 180 / .pi,
                              altitude: 1 + 0.06 * angle * sin(.pi * t))
                step == 0 ? arc.move(to: p) : arc.addLine(to: p)
            }
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 14, color: CGColor(gray: 0, alpha: 0.8))
            ctx.addPath(arc); ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.95)); ctx.setLineWidth(13)
            ctx.setLineCap(.round); ctx.setLineDash(phase: 0, lengths: [30, 24]); ctx.strokePath()
            ctx.restoreGState()
        }
    }
    for city in design.cities {
        let p = point(lat: city.lat, lon: city.lon)
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 26, color: city.color)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fillEllipse(in: CGRect(x: p.x - 34, y: p.y - 34, width: 68, height: 68))
        ctx.restoreGState()
        ctx.setFillColor(city.color); ctx.fillEllipse(in: CGRect(x: p.x - 23, y: p.y - 23, width: 46, height: 46))
    }

    // Clock badge, bottom right; it stays in the same spot whatever the globe's size.
    guard design.showsClock else {
        ctx.restoreGState()
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }
    let cc = CGPoint(x: 512 + baseR * 0.78, y: 500 - baseR * 0.78)
    let cr: CGFloat = baseR * 0.42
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

// Usage: make_icon <output dir> <world map> [design number | "options"]
// With a design number (1-5) it writes the app icon files for that design;
// "options" writes Option-1.png ... Option-5.png to compare them.
let out = CommandLine.arguments[1]
let map = WorldMap(path: CommandLine.arguments[2])
let choice = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : "5"
func write(_ rep: NSBitmapImageRep, _ name: String) {
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out).appendingPathComponent(name))
}
// Same center and radii as drawIcon uses.
func globe(macStyle: Bool) -> CGImage {
    renderGlobe(map: map, center: CGPoint(x: 512, y: design.centerY), radius: (macStyle ? 290 : 340) * design.scale)
}
if choice == "options" {
    for (index, option) in designs.enumerated() {
        design = option
        write(drawIcon(size: 1024, macStyle: false, globe: globe(macStyle: false)), "Option-\(index + 1).png")
    }
} else {
    design = designs[(Int(choice) ?? 1) - 1]
    write(drawIcon(size: 1024, macStyle: false, globe: globe(macStyle: false)), "AppIcon-iOS-1024.png")
    let macGlobe = globe(macStyle: true)
    for px in [16, 32, 64, 128, 256, 512, 1024] {
        write(drawIcon(size: CGFloat(px), macStyle: true, globe: macGlobe), "AppIcon-mac-\(px).png")
    }
}

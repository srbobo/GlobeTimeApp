#!/usr/bin/env swift
// Paints the App Store creative assets (product page header and search results art) with CoreGraphics,
// using the app's own map data and pastel palette. No dependencies.
// Usage: swift Scripts/make_store_art.swift <output-folder> [--guides]
//   --guides also writes *-guides.png copies with Apple's art safe area outlined (for checking only).
//
// Sizes and art safe areas from App Store Connect › Creative assets specifications:
//   header          3840 x 1646 (21:9), safe area 1646 x 661 at (1097, 493)
//   search results  3840 x 2560 (3:2),  safe area 2168 x 1030 at (836, 765)
// Apple's safe-area origins are measured from the top-left corner.

import AppKit
import CoreGraphics
import Foundation

let arguments = CommandLine.arguments.dropFirst()
let outputFolder = URL(fileURLWithPath: arguments.first { !$0.hasPrefix("--") } ?? "AppStoreKit/creative-assets")
let drawGuides = arguments.contains("--guides")
let scriptFolder = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let geoFolder = scriptFolder.appendingPathComponent("../GlobeTime/Resources/Geo").standardized
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [
        CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, alpha,
    ]) ?? CGColor(gray: 0.5, alpha: alpha)
}

// The app's palette (GlobeTime/Design/Palette.swift).
let ocean: UInt32 = 0xB9E2F5
let oceanDeep: UInt32 = 0xA8D6EE
let land: [UInt32] = [0xBDE8C7, 0xFAD4B8, 0xD9CCF2, 0xF8E9A8, 0xF7C6D0, 0xCFE5B8]
let ink: UInt32 = 0x4A3B5C
let coral: UInt32 = 0xFF8FA3
let sunshine: UInt32 = 0xFFE08A
let lavender: UInt32 = 0xC9B8F5
let mint: UInt32 = 0xA8E6CF
let peach: UInt32 = 0xFFC9A3
let sky: UInt32 = 0x9ED5F2

// MARK: - Map data

struct Country {
    let colorIndex: Int
    let rings: [[(lat: Double, lon: Double)]]   // outer rings and holes, drawn even-odd per polygon
    let polygons: [[[(lat: Double, lon: Double)]]]
}

func loadCountries() -> [Country] {
    let url = geoFolder.appendingPathComponent("countries.geojson")
    guard let data = try? Data(contentsOf: url),
          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let features = json["features"] as? [[String: Any]] else {
        fputs("could not read \(url.path)\n", stderr)
        exit(1)
    }
    func ring(_ raw: Any) -> [(lat: Double, lon: Double)] {
        (raw as? [[Double]] ?? []).map { (lat: $0[1], lon: $0[0]) }
    }
    return features.compactMap { feature in
        guard let properties = feature["properties"] as? [String: Any],
              let geometry = feature["geometry"] as? [String: Any],
              let type = geometry["type"] as? String,
              let coordinates = geometry["coordinates"] as? [Any] else { return nil }
        let polygons: [[[(lat: Double, lon: Double)]]]
        switch type {
        case "Polygon": polygons = [coordinates.map(ring)]
        case "MultiPolygon": polygons = coordinates.map { ($0 as? [Any] ?? []).map(ring) }
        default: return nil
        }
        return Country(colorIndex: properties["colorIndex"] as? Int ?? 0, rings: polygons.flatMap { $0 },
                       polygons: polygons)
    }
}

let countries = loadCountries()

// MARK: - Globe

/// Orthographic projection onto a globe of `radius` at `center`, looking at (`lat0`, `lon0`).
struct Globe {
    let center: CGPoint
    let radius: CGFloat
    let lat0: Double
    let lon0: Double

    /// Returns the point and whether it faces the viewer. Hidden points are pushed onto the rim.
    func project(lat: Double, lon: Double) -> (CGPoint, Bool) {
        let phi = lat * .pi / 180, lambda = (lon - lon0) * .pi / 180, phi0 = lat0 * .pi / 180
        var x = cos(phi) * sin(lambda)
        var y = cos(phi0) * sin(phi) - sin(phi0) * cos(phi) * cos(lambda)
        let facing = sin(phi0) * sin(phi) + cos(phi0) * cos(phi) * cos(lambda) >= 0
        if !facing {
            let length = max(1e-9, (x * x + y * y).squareRoot())
            x /= length
            y /= length
        }
        return (CGPoint(x: center.x + radius * x, y: center.y + radius * y), facing)
    }

    var rect: CGRect { CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2) }

    /// Adds a ring to `path`, densified so long straight edges follow the sphere. Returns false if fully hidden.
    func addRing(_ ring: [(lat: Double, lon: Double)], to path: CGMutablePath) -> Bool {
        guard ring.count > 2 else { return false }
        var points: [CGPoint] = []
        var anyFacing = false
        for index in 0..<ring.count {
            let start = ring[index], end = ring[(index + 1) % ring.count]
            let steps = max(1, Int((max(abs(end.lat - start.lat), abs(end.lon - start.lon)) / 1.5).rounded(.up)))
            for step in 0..<steps {
                let t = Double(step) / Double(steps)
                let (point, facing) = project(lat: start.lat + (end.lat - start.lat) * t,
                                              lon: start.lon + (end.lon - start.lon) * t)
                anyFacing = anyFacing || facing
                points.append(point)
            }
        }
        guard anyFacing else { return false }
        path.addLines(between: points)
        path.closeSubpath()
        return true
    }
}

func drawGlobe(_ globe: Globe, in context: CGContext) {
    let rect = globe.rect

    // Soft shadow under the globe.
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -globe.radius * 0.06), blur: globe.radius * 0.22,
                      color: color(ink, 0.22))
    context.setFillColor(color(ocean))
    context.fillEllipse(in: rect)
    context.restoreGState()

    // Glow behind, like the app's globe halo.
    context.saveGState()
    context.addEllipse(in: rect.insetBy(dx: -globe.radius * 0.35, dy: -globe.radius * 0.35))
    context.addEllipse(in: rect)
    context.clip(using: .evenOdd)
    if let glow = CGGradient(colorsSpace: colorSpace, colors: [color(0xFFFFFF, 0.55), color(0xFFFFFF, 0)] as CFArray,
                             locations: [0, 1]) {
        context.drawRadialGradient(glow, startCenter: globe.center, startRadius: globe.radius,
                                   endCenter: globe.center, endRadius: globe.radius * 1.35, options: [])
    }
    context.restoreGState()

    context.saveGState()
    context.addEllipse(in: rect)
    context.clip()

    // Ocean with soft latitude bands, as on the in-app texture.
    context.setFillColor(color(ocean))
    context.fill(rect)
    context.setFillColor(color(oceanDeep, 0.35))
    for band in stride(from: -90.0, to: 90.0, by: 30.0) {
        let path = CGMutablePath()
        var ring: [(lat: Double, lon: Double)] = []
        for step in 0...72 { ring.append((lat: band, lon: Double(step) * 5 - 180)) }
        for step in (0...72).reversed() { ring.append((lat: band + 15, lon: Double(step) * 5 - 180)) }
        _ = globe.addRing(ring, to: path)
        context.addPath(path)
        context.fillPath()
    }

    // Countries.
    for country in countries {
        for polygon in country.polygons {
            let path = CGMutablePath()
            var visible = false
            for ring in polygon { visible = globe.addRing(ring, to: path) || visible }
            guard visible else { continue }
            context.addPath(path)
            context.setFillColor(color(land[country.colorIndex % land.count]))
            context.fillPath(using: .evenOdd)
        }
    }
    context.setLineJoin(.round)
    context.setLineWidth(max(2, globe.radius / 220))
    context.setStrokeColor(color(0xFFFFFF, 0.85))
    for country in countries {
        for ring in country.rings {
            let path = CGMutablePath()
            if globe.addRing(ring, to: path) {
                context.addPath(path)
                context.strokePath()
            }
        }
    }

    drawLighting(globe, in: context)
    context.restoreGState()

    context.setStrokeColor(color(0xFFFFFF, 0.9))
    context.setLineWidth(max(3, globe.radius / 90))
    context.strokeEllipse(in: rect)
}

/// A soft highlight upper-left and a gentle rim, drawn while clipped to the globe.
func drawLighting(_ globe: Globe, in context: CGContext) {
    if let highlight = CGGradient(colorsSpace: colorSpace,
                                  colors: [color(0xFFFFFF, 0.45), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1]) {
        let spot = CGPoint(x: globe.center.x - globe.radius * 0.38, y: globe.center.y + globe.radius * 0.42)
        context.drawRadialGradient(highlight, startCenter: spot, startRadius: 0, endCenter: spot,
                                   endRadius: globe.radius * 0.95, options: [])
    }
    if let rim = CGGradient(colorsSpace: colorSpace, colors: [color(0x6FA9CF, 0), color(0x6FA9CF, 0.28)] as CFArray,
                            locations: [0, 1]) {
        context.drawRadialGradient(rim, startCenter: globe.center, startRadius: globe.radius * 0.72,
                                   endCenter: globe.center, endRadius: globe.radius, options: [])
    }
}

/// The app's coral pin, standing on (`lat`, `lon`).
func drawPin(on globe: Globe, lat: Double, lon: Double, in context: CGContext) {
    let (base, _) = globe.project(lat: lat, lon: lon)
    let scale = globe.radius / 330
    let head = CGPoint(x: base.x + 26 * scale, y: base.y + 120 * scale)
    let headRadius = 38 * scale
    context.saveGState()
    context.setFillColor(color(ink, 0.18))
    context.fillEllipse(in: CGRect(x: base.x - 16 * scale, y: base.y - 7 * scale, width: 32 * scale, height: 14 * scale))
    context.setLineCap(.round)
    context.setLineWidth(12 * scale)
    context.setStrokeColor(color(0x5B4A6E))
    context.move(to: base)
    context.addLine(to: head)
    context.strokePath()
    context.setShadow(offset: CGSize(width: 0, height: -6 * scale), blur: 14 * scale, color: color(ink, 0.25))
    context.setFillColor(color(coral))
    context.fillEllipse(in: CGRect(x: head.x - headRadius, y: head.y - headRadius,
                                   width: headRadius * 2, height: headRadius * 2))
    context.restoreGState()
    context.setFillColor(color(0xFFFFFF, 0.75))
    context.fillEllipse(in: CGRect(x: head.x - headRadius * 0.55, y: head.y + headRadius * 0.12,
                                   width: headRadius * 0.5, height: headRadius * 0.4))
}

// MARK: - Scenery

func drawSky(_ size: CGSize, in context: CGContext) {
    if let gradient = CGGradient(colorsSpace: colorSpace,
                                 colors: [color(0xFBEFFF), color(0xEFEAFF), color(0xDDF0FF)] as CFArray,
                                 locations: [0, 0.5, 1]) {
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size.height), end: CGPoint(x: size.width * 0.3, y: 0),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}

/// Big soft pastel circles, like the icon's background.
func drawBlobs(_ blobs: [(CGFloat, CGFloat, CGFloat, UInt32)], in context: CGContext) {
    for (x, y, radius, hex) in blobs {
        if let gradient = CGGradient(colorsSpace: colorSpace, colors: [color(hex, 0.55), color(hex, 0)] as CFArray,
                                     locations: [0.55, 1]) {
            let center = CGPoint(x: x, y: y)
            context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center,
                                       endRadius: radius, options: [])
        }
    }
}

func drawCloud(at center: CGPoint, width: CGFloat, in context: CGContext) {
    let puffs: [(CGFloat, CGFloat, CGFloat)] = [(-0.32, 0, 0.2), (-0.1, 0.1, 0.27), (0.17, 0.05, 0.23), (0.36, -0.02, 0.15)]
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -width * 0.02), blur: width * 0.06, color: color(0x8FA8D8, 0.18))
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    context.setFillColor(color(0xFFFFFF, 0.95))
    for (dx, dy, r) in puffs {
        context.fillEllipse(in: CGRect(x: center.x + (dx - r) * width, y: center.y + (dy - r) * width,
                                       width: r * 2 * width, height: r * 2 * width))
    }
    let base = CGRect(x: center.x - 0.45 * width, y: center.y - 0.16 * width, width: 0.9 * width, height: 0.2 * width)
    context.addPath(CGPath(roundedRect: base, cornerWidth: 0.1 * width, cornerHeight: 0.1 * width, transform: nil))
    context.fillPath()
    context.endTransparencyLayer()
    context.restoreGState()
}

func drawStar(at center: CGPoint, radius: CGFloat, hex: UInt32, in context: CGContext) {
    let path = CGMutablePath()
    for index in 0..<10 {
        let angle = CGFloat(index) * .pi / 5 + .pi / 2
        let r = index.isMultiple(of: 2) ? radius : radius * 0.48
        let point = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
        index == 0 ? path.move(to: point) : path.addLine(to: point)
    }
    path.closeSubpath()
    context.saveGState()
    context.addPath(path)
    context.setLineJoin(.round)
    context.setLineWidth(radius * 0.22)
    context.setStrokeColor(color(hex))
    context.setFillColor(color(hex))
    context.drawPath(using: .fillStroke)
    context.restoreGState()
}

func drawSparkle(at center: CGPoint, radius: CGFloat, in context: CGContext) {
    context.setFillColor(color(0xFFFFFF, 0.95))
    let path = CGMutablePath()
    path.move(to: CGPoint(x: center.x, y: center.y + radius))
    path.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: center)
    path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: center)
    path.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: center)
    path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: center)
    context.addPath(path)
    context.fillPath()
}

func drawMoon(at center: CGPoint, radius: CGFloat, in context: CGContext) {
    context.saveGState()
    context.setShadow(offset: .zero, blur: radius * 0.6, color: color(sunshine, 0.7))
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    context.setFillColor(color(0xFFE9A6))
    context.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    context.setBlendMode(.clear)
    let bite = CGPoint(x: center.x + radius * 0.45, y: center.y + radius * 0.3)
    context.fillEllipse(in: CGRect(x: bite.x - radius * 0.85, y: bite.y - radius * 0.85,
                                   width: radius * 1.7, height: radius * 1.7))
    context.endTransparencyLayer()
    context.restoreGState()
}

/// A dashed travel arc between two points, bowing upward by `lift`.
func drawArc(from start: CGPoint, to end: CGPoint, lift: CGFloat, width: CGFloat, in context: CGContext) {
    let control = CGPoint(x: (start.x + end.x) / 2, y: max(start.y, end.y) + lift)
    context.saveGState()
    context.setLineCap(.round)
    context.setLineWidth(width)
    context.setStrokeColor(color(0xFFFFFF, 0.95))
    context.setLineDash(phase: 0, lengths: [0.1, width * 2.6])
    context.move(to: start)
    context.addQuadCurve(to: end, control: control)
    context.strokePath()
    context.restoreGState()
}

/// A speech bubble saying hello, with the country's flag (Apple's emoji, as in the app).
func drawHello(_ word: String, flag: String, at center: CGPoint, fontSize: CGFloat, tint: UInt32, tailLeft: Bool,
               in context: CGContext) {
    let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: fontSize) } ?? font
    let text = NSAttributedString(string: word, attributes: [.font: rounded, .foregroundColor: NSColor(cgColor: color(ink)) ?? NSColor.black])
    let emoji = NSAttributedString(string: flag, attributes: [.font: NSFont(name: "Apple Color Emoji", size: fontSize * 0.95)
                                                                  ?? NSFont.systemFont(ofSize: fontSize)])
    let textSize = text.size(), emojiSize = emoji.size()
    let gap = fontSize * 0.3, padX = fontSize * 0.6, padY = fontSize * 0.36
    let bubble = CGRect(x: center.x - (emojiSize.width + gap + textSize.width) / 2 - padX,
                        y: center.y - textSize.height / 2 - padY,
                        width: emojiSize.width + gap + textSize.width + padX * 2, height: textSize.height + padY * 2)
    let path = CGMutablePath()
    path.addRoundedRect(in: bubble, cornerWidth: bubble.height / 2, cornerHeight: bubble.height / 2)
    let tailX = tailLeft ? bubble.minX + bubble.height * 0.7 : bubble.maxX - bubble.height * 0.7
    let tipX = tailLeft ? tailX - fontSize * 0.25 : tailX + fontSize * 0.25
    path.move(to: CGPoint(x: tailX - fontSize * 0.32, y: bubble.minY + 2))
    path.addLine(to: CGPoint(x: tipX, y: bubble.minY - fontSize * 0.42))
    path.addLine(to: CGPoint(x: tailX + fontSize * 0.32, y: bubble.minY + 2))
    path.closeSubpath()

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -fontSize * 0.08), blur: fontSize * 0.35, color: color(ink, 0.16))
    context.addPath(path)
    context.setFillColor(color(0xFFFFFF, 0.97))
    context.fillPath()
    context.restoreGState()
    context.addPath(CGPath(roundedRect: bubble.insetBy(dx: fontSize * 0.07, dy: fontSize * 0.07),
                           cornerWidth: bubble.height / 2, cornerHeight: bubble.height / 2, transform: nil))
    context.setStrokeColor(color(tint, 0.9))
    context.setLineWidth(fontSize * 0.07)
    context.strokePath()

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    let originX = bubble.minX + padX
    emoji.draw(at: CGPoint(x: originX, y: center.y - emojiSize.height / 2))
    text.draw(at: CGPoint(x: originX + emojiSize.width + gap, y: center.y - textSize.height / 2))
    NSGraphicsContext.restoreGraphicsState()
}

// MARK: - Output

func render(name: String, width: Int, height: Int, safeArea: CGRect, draw: (CGContext, CGSize) -> Void) {
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
        fputs("could not create context\n", stderr)
        exit(1)
    }
    context.setAllowsAntialiasing(true)
    context.setShouldAntialias(true)
    context.interpolationQuality = .high
    draw(context, CGSize(width: width, height: height))
    write(context, to: outputFolder.appendingPathComponent("\(name).png"))
    if drawGuides {
        // Apple measures the safe area from the top-left; CoreGraphics draws from the bottom-left.
        let flipped = CGRect(x: safeArea.minX, y: CGFloat(height) - safeArea.maxY, width: safeArea.width,
                             height: safeArea.height)
        context.setStrokeColor(color(0xE0245E))
        context.setLineWidth(6)
        context.setLineDash(phase: 0, lengths: [30, 18])
        context.stroke(flipped)
        write(context, to: outputFolder.appendingPathComponent("guides/\(name)-guides.png"))
    }
}

func write(_ context: CGContext, to url: URL) {
    guard let image = context.makeImage() else { exit(1) }
    let rep = NSBitmapImageRep(cgImage: image)
    guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    do {
        try png.write(to: url)
        print("wrote \(url.path) (\(image.width) x \(image.height))")
    } catch {
        fputs("could not write \(url.path): \(error)\n", stderr)
        exit(1)
    }
}

// Product page header, 21:9. The globe and pin stay inside the safe area; the scenery fills the rest.
render(name: "header-3840x1646", width: 3840, height: 1646,
       safeArea: CGRect(x: 1097, y: 493, width: 1646, height: 661)) { context, size in
    drawSky(size, in: context)
    drawBlobs([(420, 1380, 620, lavender), (3460, 1320, 560, mint), (3300, 260, 600, peach),
               (600, 200, 520, sky), (1920, 1700, 700, 0xF7C6D0)], in: context)
    for (x, y, r, hex) in [(330.0, 1290.0, 30.0, sunshine), (760.0, 1470.0, 20.0, 0xFFFFFF), (1180.0, 1360.0, 24.0, sunshine),
                           (2700.0, 1450.0, 22.0, 0xFFFFFF), (3080.0, 1500.0, 30.0, sunshine), (3600.0, 980.0, 22.0, sunshine),
                           (240.0, 700.0, 22.0, 0xFFFFFF), (3700.0, 420.0, 26.0, 0xFFFFFF), (1500.0, 1520.0, 18.0, 0xFFFFFF)] {
        drawStar(at: CGPoint(x: x, y: y), radius: CGFloat(r), hex: UInt32(hex), in: context)
    }
    for (x, y, r) in [(980.0, 1180.0, 26.0), (2880.0, 1240.0, 30.0), (520.0, 460.0, 24.0), (3380.0, 700.0, 26.0),
                      (2160.0, 1520.0, 20.0)] {
        drawSparkle(at: CGPoint(x: x, y: y), radius: CGFloat(r), in: context)
    }
    drawMoon(at: CGPoint(x: 3600, y: 1400), radius: 110, in: context)
    drawCloud(at: CGPoint(x: 560, y: 980), width: 560, in: context)
    drawCloud(at: CGPoint(x: 3330, y: 520), width: 620, in: context)
    drawCloud(at: CGPoint(x: 2990, y: 260), width: 360, in: context)
    drawCloud(at: CGPoint(x: 820, y: 300), width: 420, in: context)

    let globe = Globe(center: CGPoint(x: 1920, y: size.height / 2), radius: 318, lat0: 18, lon0: 12)
    let left = CGPoint(x: 1240, y: 640), right = CGPoint(x: 2600, y: 1010)
    drawArc(from: CGPoint(x: 560, y: 1120), to: left, lift: 220, width: 16, in: context)
    drawArc(from: right, to: CGPoint(x: 3300, y: 660), lift: 200, width: 16, in: context)
    drawGlobe(globe, in: context)
    drawPin(on: globe, lat: 0.5, lon: 37.9, in: context)   // Kenya, as in the "Meet the country" screenshot

    drawHello("Hola!", flag: "🇲🇽", at: CGPoint(x: 1010, y: 1300), fontSize: 96, tint: peach, tailLeft: false, in: context)
    drawHello("Bonjour!", flag: "🇫🇷", at: CGPoint(x: 2860, y: 1330), fontSize: 96, tint: lavender, tailLeft: true, in: context)
    drawHello("Jambo!", flag: "🇰🇪", at: CGPoint(x: 2880, y: 400), fontSize: 96, tint: mint, tailLeft: true, in: context)
    drawHello("Konnichiwa!", flag: "🇯🇵", at: CGPoint(x: 640, y: 560), fontSize: 96, tint: 0xF7C6D0, tailLeft: false,
              in: context)
}

// Search results, 3:2. Bigger globe and the hellos sit inside the safe area, since this tile is small.
render(name: "search-results-3840x2560", width: 3840, height: 2560,
       safeArea: CGRect(x: 836, y: 765, width: 2168, height: 1030)) { context, size in
    drawSky(size, in: context)
    drawBlobs([(500, 2150, 900, lavender), (3400, 2100, 820, mint), (3300, 450, 880, peach),
               (520, 420, 760, sky), (1920, 2700, 900, 0xF7C6D0)], in: context)
    for (x, y, r, hex) in [(420.0, 1700.0, 40.0, sunshine), (980.0, 2280.0, 28.0, 0xFFFFFF), (2900.0, 2330.0, 30.0, 0xFFFFFF),
                           (3420.0, 1500.0, 40.0, sunshine), (380.0, 950.0, 30.0, 0xFFFFFF), (3560.0, 860.0, 28.0, 0xFFFFFF),
                           (1500.0, 2380.0, 26.0, sunshine), (2400.0, 230.0, 30.0, sunshine)] {
        drawStar(at: CGPoint(x: x, y: y), radius: CGFloat(r), hex: UInt32(hex), in: context)
    }
    for (x, y, r) in [(720.0, 1400.0, 34.0), (3160.0, 1880.0, 36.0), (1180.0, 380.0, 30.0), (3020.0, 760.0, 32.0)] {
        drawSparkle(at: CGPoint(x: x, y: y), radius: CGFloat(r), in: context)
    }
    drawMoon(at: CGPoint(x: 3260, y: 2260), radius: 150, in: context)
    drawCloud(at: CGPoint(x: 560, y: 1980), width: 700, in: context)
    drawCloud(at: CGPoint(x: 3360, y: 640), width: 760, in: context)
    drawCloud(at: CGPoint(x: 720, y: 520), width: 520, in: context)

    let globe = Globe(center: CGPoint(x: 1920, y: size.height / 2), radius: 500, lat0: 18, lon0: 12)
    drawGlobe(globe, in: context)
    drawPin(on: globe, lat: 0.5, lon: 37.9, in: context)

    // Safe area spans x 836...3004 and (bottom-up) y 765...1795.
    drawHello("Hola!", flag: "🇲🇽", at: CGPoint(x: 1140, y: 1650), fontSize: 92, tint: peach, tailLeft: false, in: context)
    drawHello("Bonjour!", flag: "🇫🇷", at: CGPoint(x: 2680, y: 1650), fontSize: 92, tint: lavender, tailLeft: true,
              in: context)
    drawHello("Jambo!", flag: "🇰🇪", at: CGPoint(x: 1150, y: 930), fontSize: 92, tint: mint, tailLeft: false, in: context)
    drawHello("Konnichiwa!", flag: "🇯🇵", at: CGPoint(x: 2590, y: 930), fontSize: 92, tint: 0xF7C6D0, tailLeft: true,
              in: context)
}

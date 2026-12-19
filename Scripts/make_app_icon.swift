#!/usr/bin/env swift
// Paints the Globe Time app icon (1024x1024 PNG) with CoreGraphics. No dependencies.
// Usage: swift Scripts/make_app_icon.swift GlobeTime/Assets.xcassets/AppIcon.appiconset/AppIcon.png

import AppKit
import CoreGraphics
import Foundation

let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "GlobeTime/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
let size = 1024
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [
        CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255, alpha,
    ]) ?? CGColor(gray: 0.5, alpha: 1)
}

guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                              space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {  // App Store icons must have no alpha channel
    fputs("could not create context\n", stderr)
    exit(1)
}
context.setAllowsAntialiasing(true)
context.setShouldAntialias(true)

// Sky gradient background.
let skyColors = [color(0xFDF4FF), color(0xDCEEFF)] as CFArray
if let gradient = CGGradient(colorsSpace: colorSpace, colors: skyColors, locations: [0, 1]) {
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: CGFloat(size)), end: CGPoint(x: 0, y: 0), options: [])
}

// Soft clouds.
for (cx, cy, radius, hex) in [(200.0, 860.0, 230.0, 0xD9CCF2), (860.0, 760.0, 200.0, 0xBDE8C7), (180.0, 220.0, 190.0, 0xFAD4B8)] {
    context.setFillColor(color(UInt32(hex), 0.45))
    context.fillEllipse(in: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2))
}

// Globe shadow, then globe.
let center = CGPoint(x: 512, y: 500)
let globeRadius: CGFloat = 330
context.setFillColor(color(0x4A3B5C, 0.12))
context.fillEllipse(in: CGRect(x: center.x - globeRadius + 10, y: center.y - globeRadius - 26, width: globeRadius * 2, height: globeRadius * 2))
let globeRect = CGRect(x: center.x - globeRadius, y: center.y - globeRadius, width: globeRadius * 2, height: globeRadius * 2)
context.setFillColor(color(0xB9E2F5))
context.fillEllipse(in: globeRect)

// Pastel continents clipped to the globe.
context.saveGState()
context.addEllipse(in: globeRect)
context.clip()
func blob(_ points: [(CGFloat, CGFloat)], _ hex: UInt32) {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: points[0].0, y: points[0].1))
    for index in 1..<points.count {
        let prev = points[index - 1]
        let next = points[index]
        let control = CGPoint(x: (prev.0 + next.0) / 2 + 18, y: (prev.1 + next.1) / 2 - 12)
        path.addQuadCurve(to: CGPoint(x: next.0, y: next.1), control: control)
    }
    path.closeSubpath()
    context.setFillColor(color(hex))
    context.addPath(path)
    context.fillPath()
    context.setStrokeColor(color(0xFFFFFF, 0.9))
    context.setLineWidth(8)
    context.addPath(path)
    context.strokePath()
}
blob([(250, 700), (380, 760), (470, 700), (430, 580), (330, 540), (260, 600)], 0xBDE8C7)
blob([(360, 520), (430, 500), (470, 400), (420, 300), (360, 340), (330, 440)], 0xFAD4B8)
blob([(560, 720), (700, 740), (820, 660), (800, 540), (690, 520), (590, 600)], 0xD9CCF2)
blob([(620, 480), (720, 470), (760, 380), (700, 310), (620, 350)], 0xF8E9A8)
blob([(500, 230), (640, 240), (700, 200), (620, 170), (520, 180)], 0xF7C6D0)
context.restoreGState()

// Globe outline and highlight.
context.setStrokeColor(color(0xFFFFFF, 0.95))
context.setLineWidth(14)
context.strokeEllipse(in: globeRect)
context.setFillColor(color(0xFFFFFF, 0.55))
context.fillEllipse(in: CGRect(x: center.x - 230, y: center.y + 130, width: 150, height: 90))

// Pin.
let pinBase = CGPoint(x: 600, y: 560)
context.setStrokeColor(color(0x4A3B5C))
context.setLineWidth(22)
context.setLineCap(.round)
context.move(to: pinBase)
context.addLine(to: CGPoint(x: pinBase.x + 40, y: pinBase.y + 150))
context.strokePath()
context.setFillColor(color(0xFF8FA3))
context.fillEllipse(in: CGRect(x: pinBase.x + 40 - 78, y: pinBase.y + 150 - 78, width: 156, height: 156))
context.setFillColor(color(0xFFFFFF, 0.9))
context.fillEllipse(in: CGRect(x: pinBase.x + 40 - 50, y: pinBase.y + 150 + 10, width: 46, height: 36))

guard let image = context.makeImage() else {
    fputs("could not make image\n", stderr)
    exit(1)
}
let rep = NSBitmapImageRep(cgImage: image)
guard let png = rep.representation(using: .png, properties: [:]) else {
    fputs("could not encode png\n", stderr)
    exit(1)
}
do {
    try png.write(to: URL(fileURLWithPath: outputPath))
    print("wrote \(outputPath)")
} catch {
    fputs("could not write \(outputPath): \(error)\n", stderr)
    exit(1)
}

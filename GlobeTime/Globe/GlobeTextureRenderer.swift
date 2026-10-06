import CoreGraphics
import Foundation

/// An RGBA8 bitmap with row 0 at the top. Plain bytes so it can cross threads.
struct TextureBitmap: Sendable {
    let width: Int
    let height: Int
    let rgba: [UInt8]

    func pixel(x: Int, y: Int) -> RGBAColor {
        let index = (y * width + x) * 4
        return RGBAColor(red: Double(rgba[index]) / 255, green: Double(rgba[index + 1]) / 255,
                         blue: Double(rgba[index + 2]) / 255, alpha: Double(rgba[index + 3]) / 255)
    }

    /// The color under a geographic coordinate.
    func color(at coordinate: GeoCoordinate) -> RGBAColor {
        let point = SphereMath.pixel(latitude: coordinate.latitude, longitude: coordinate.longitude,
                                     width: width, height: height)
        let x = min(width - 1, max(0, Int(point.x)))
        let y = min(height - 1, max(0, Int(point.y)))
        return pixel(x: x, y: y)
    }

    func makeCGImage() -> CGImage? {
        let bytesPerRow = width * 4
        guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bytesPerRow,
                       space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// Paints the pastel equirectangular map from the atlas polygons, so the picture
/// on the globe always matches the lookup data underneath the pin.
enum GlobeTextureRenderer {
    enum RenderError: Error {
        case contextUnavailable
    }

    /// - Parameter width: image width in pixels (height is width / 2).
    static func render(atlas: WorldAtlas, width: Int) throws -> TextureBitmap {
        let width = max(64, width)
        let height = width / 2
        let bytesPerRow = width * 4
        var bytes = [UInt8](repeating: 0, count: bytesPerRow * height)

        try bytes.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress,
                  let context = CGContext(data: base, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: bytesPerRow,
                                          space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw RenderError.contextUnavailable
            }
            // Flip so that y grows downward (row 0 = north).
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            context.setAllowsAntialiasing(true)
            context.setShouldAntialias(true)

            drawOcean(in: context, width: width, height: height)
            for country in atlas.countries {
                let path = makePath(for: country.shape, width: width, height: height)
                context.addPath(path)
                context.setFillColor(cgColor(Palette.landColor(index: country.colorIndex)))
                context.fillPath(using: .evenOdd)
            }
            context.setLineJoin(.round)
            context.setLineCap(.round)
            context.setLineWidth(max(1, CGFloat(width) / 2048))
            context.setStrokeColor(cgColor(Palette.stateBorder))
            for state in atlas.states {
                context.addPath(makePath(for: state.shape, width: width, height: height))
                context.strokePath()
            }
            context.setLineWidth(max(1.2, CGFloat(width) / 1400))
            context.setStrokeColor(cgColor(Palette.border))
            for country in atlas.countries {
                context.addPath(makePath(for: country.shape, width: width, height: height))
                context.strokePath()
            }
        }
        return TextureBitmap(width: width, height: height, rgba: bytes)
    }

    private static func drawOcean(in context: CGContext, width: Int, height: Int) {
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(cgColor(Palette.ocean))
        context.fill(rect)
        // Soft horizontal bands make the water feel hand-painted.
        let bands = 12
        for band in 0..<bands where band.isMultiple(of: 2) {
            let bandHeight = CGFloat(height) / CGFloat(bands)
            let bandRect = CGRect(x: 0, y: bandHeight * CGFloat(band), width: CGFloat(width), height: bandHeight)
            context.setFillColor(cgColor(RGBAColor(red: Palette.oceanDeep.red, green: Palette.oceanDeep.green,
                                                   blue: Palette.oceanDeep.blue, alpha: 0.35)))
            context.fill(bandRect)
        }
    }

    static func makePath(for shape: GeoShape, width: Int, height: Int) -> CGPath {
        let path = CGMutablePath()
        for polygon in shape.polygons {
            addRing(polygon.outer, to: path, width: width, height: height)
            for hole in polygon.holes {
                addRing(hole, to: path, width: width, height: height)
            }
        }
        return path
    }

    private static func addRing(_ ring: GeoRing, to path: CGMutablePath, width: Int, height: Int) {
        guard let first = ring.points.first else { return }
        let start = SphereMath.pixel(latitude: first.y, longitude: first.x, width: width, height: height)
        path.move(to: CGPoint(x: start.x, y: start.y))
        for point in ring.points.dropFirst() {
            let pixel = SphereMath.pixel(latitude: point.y, longitude: point.x, width: width, height: height)
            path.addLine(to: CGPoint(x: pixel.x, y: pixel.y))
        }
        path.closeSubpath()
    }

    private static func cgColor(_ color: RGBAColor) -> CGColor {
        CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
    }
}

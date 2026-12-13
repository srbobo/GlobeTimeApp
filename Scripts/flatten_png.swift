// Redraws PNGs onto an opaque canvas with no alpha channel, as App Store Connect requires for
// screenshots and icons. No dependencies.
// Usage: swift Scripts/flatten_png.swift file.png [file.png ...]
import AppKit

var failed = false
for path in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath: path)
    guard let source = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil),
          let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: source.width, height: source.height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
        fputs("could not read \(path)\n", stderr)
        failed = true
        continue
    }
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: source.width, height: source.height))
    context.draw(source, in: CGRect(x: 0, y: 0, width: source.width, height: source.height))
    guard let flat = context.makeImage(),
          let png = NSBitmapImageRep(cgImage: flat).representation(using: .png, properties: [:]) else {
        fputs("could not flatten \(path)\n", stderr)
        failed = true
        continue
    }
    do { try png.write(to: url) } catch {
        fputs("could not write \(path): \(error)\n", stderr)
        failed = true
    }
}
exit(failed ? 1 : 0)

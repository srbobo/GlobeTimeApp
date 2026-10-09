import SwiftUI

enum AvatarPose {
    /// Head and shoulders on a soft round backdrop (profiles, header chip).
    case portrait
    /// Full body peering through a spyglass and waving (quiz fallback, celebrations).
    case exploring

    /// Drawing coordinates the painter works in; the view scales them to fit.
    var designSize: CGSize {
        switch self {
        case .portrait: return CGSize(width: 100, height: 100)
        case .exploring: return CGSize(width: 100, height: 130)
        }
    }
}

/// A cute explorer drawn entirely with vector shapes, so it is crisp at any size and needs no image assets.
struct ExplorerAvatarView: View {
    let kind: AvatarKind
    var pose: AvatarPose = .portrait

    var body: some View {
        Canvas { context, size in
            let design = pose.designSize
            let scale = min(size.width / design.width, size.height / design.height)
            var scaled = context
            scaled.translateBy(x: (size.width - design.width * scale) / 2, y: (size.height - design.height * scale) / 2)
            scaled.scaleBy(x: scale, y: scale)
            let painter = AvatarPainter(context: scaled, kind: kind)
            switch pose {
            case .portrait: painter.drawPortrait()
            case .exploring: painter.drawExploring()
            }
        }
        .aspectRatio(pose.designSize.width / pose.designSize.height, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(kind.title)
        .accessibilityAddTraits(.isImage)
    }
}

/// Paints the explorer in design coordinates.
struct AvatarPainter {
    let context: GraphicsContext
    let kind: AvatarKind
    private let lineWidth: CGFloat = 1.8
    private typealias Colors = Palette.Avatar

    private var hairColor: RGBAColor { kind == .boy ? Colors.boyHair : Colors.girlHair }
    private var scarfColor: RGBAColor { kind == .boy ? Colors.boyScarf : Colors.girlScarf }
    private var backdropColor: RGBAColor { kind == .boy ? Colors.boyBackdrop : Colors.girlBackdrop }

    // MARK: - Poses

    func drawPortrait() {
        let backdrop = circle(CGPoint(x: 50, y: 50), 49)
        context.fill(backdrop, with: .color(backdropColor.color))
        var clipped = context
        clipped.clip(to: backdrop)
        let inside = AvatarPainter(context: clipped, kind: kind)
        inside.drawShoulders()
        inside.drawHead(center: CGPoint(x: 50, y: 52), radius: 22)
        context.stroke(backdrop, with: .color(Colors.white.color), lineWidth: 2.5)
    }

    func drawExploring() {
        drawSparkles()
        context.fill(ellipse(CGPoint(x: 50, y: 123), 33, 5), with: .color(Colors.ground.color))
        shape(roundedRect(28, 58, 16, 26, 5), Colors.backpack)
        drawLegs()
        drawTorso()
        drawArm(points: [CGPoint(x: 63, y: 62), CGPoint(x: 73, y: 57), CGPoint(x: 77, y: 46)], hand: CGPoint(x: 77, y: 44))
        shape(circle(CGPoint(x: 63, y: 62), 5), Colors.shirt)
        drawHead(center: CGPoint(x: 50, y: 32), radius: 15)
        drawSpyglass(eye: CGPoint(x: 44.5, y: 34.5))
        drawArm(points: [CGPoint(x: 37, y: 62), CGPoint(x: 26, y: 52), CGPoint(x: 30, y: 32)], hand: CGPoint(x: 30, y: 31))
        shape(circle(CGPoint(x: 37, y: 62), 5), Colors.shirt)
    }

    // MARK: - Body parts

    private func drawShoulders() {
        shape(roundedRect(44, 70, 12, 12, 3), Colors.skin)
        shape(roundedRect(18, 79, 64, 40, 18), Colors.shirt)
        shape(polygon([CGPoint(x: 39, y: 79), CGPoint(x: 50, y: 89), CGPoint(x: 34, y: 91)]), Colors.shirtShade)
        shape(polygon([CGPoint(x: 61, y: 79), CGPoint(x: 50, y: 89), CGPoint(x: 66, y: 91)]), Colors.shirtShade)
        shape(polygon([CGPoint(x: 42, y: 80), CGPoint(x: 58, y: 80), CGPoint(x: 50, y: 94)]), scarfColor)
    }

    private func drawLegs() {
        shape(roundedRect(40, 94, 8, 19, 3), Colors.skin)
        shape(roundedRect(52, 94, 8, 19, 3), Colors.skin)
        shape(roundedRect(36.5, 110, 12.5, 9, 3.5), Colors.boots)
        shape(roundedRect(51, 110, 12.5, 9, 3.5), Colors.boots)
        if kind == .girl {
            shape(polygon([CGPoint(x: 38, y: 84), CGPoint(x: 62, y: 84), CGPoint(x: 67, y: 101), CGPoint(x: 33, y: 101)]),
                  Colors.shorts)
        } else {
            shape(roundedRect(37, 84, 26, 14, 3), Colors.shorts)
        }
    }

    private func drawTorso() {
        shape(roundedRect(46, 44, 8, 15, 2), Colors.skin)
        shape(roundedRect(36, 57, 28, 30, 8), Colors.shirt)
        shape(roundedRect(52, 66, 7, 6, 1.5), Colors.shirtShade)
        shape(roundedRect(36, 81, 28, 4, 1), Colors.hatBand)
        shape(polygon([CGPoint(x: 43, y: 57), CGPoint(x: 57, y: 57), CGPoint(x: 50, y: 67)]), scarfColor)
    }

    /// A bent arm drawn as a thick outlined stroke ending in a round hand.
    private func drawArm(points: [CGPoint], hand: CGPoint) {
        var path = Path()
        path.addLines(points)
        context.stroke(path, with: .color(Colors.outline.color), style: StrokeStyle(lineWidth: 8.6, lineCap: .round, lineJoin: .round))
        context.stroke(path, with: .color(Colors.skin.color), style: StrokeStyle(lineWidth: 5.4, lineCap: .round, lineJoin: .round))
        shape(circle(hand, 4.4), Colors.skin)
    }

    private func drawSpyglass(eye: CGPoint) {
        var glass = context
        glass.translateBy(x: eye.x, y: eye.y)
        glass.rotate(by: .degrees(-160))
        let painter = AvatarPainter(context: glass, kind: kind)
        painter.shape(roundedRect(1, -3.2, 10, 6.4, 1.5), Colors.brassShade)
        painter.shape(roundedRect(10, -4, 10, 8, 1.5), Colors.brass)
        painter.shape(roundedRect(19, -5, 12, 10, 1.5), Colors.brass)
        painter.shape(ellipse(CGPoint(x: 31, y: 0), 1.8, 5), Colors.lens)
    }

    private func drawSparkles() {
        for (center, size) in [(CGPoint(x: 13, y: 14), 5.0), (CGPoint(x: 86, y: 22), 4.0), (CGPoint(x: 78, y: 8), 3.0)] {
            context.fill(sparkle(center: center, size: size), with: .color(Palette.sunshine.color))
        }
    }

    /// The head is designed at radius 22 and scaled to `radius`.
    func drawHead(center: CGPoint, radius: CGFloat) {
        let unit = radius / 22
        func point(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint {
            CGPoint(x: center.x + dx * unit, y: center.y + dy * unit)
        }
        if kind == .girl { drawPigtails(point: point, unit: unit) }
        shape(circle(point(-21, 2), 4.5 * unit), Colors.skin)
        shape(circle(point(21, 2), 4.5 * unit), Colors.skin)
        shape(circle(center, radius), Colors.skin)
        drawHair(point: point)
        drawFace(point: point, unit: unit)
        drawHat(point: point, unit: unit)
    }

    private func drawPigtails(point: (CGFloat, CGFloat) -> CGPoint, unit: CGFloat) {
        for side: CGFloat in [-1, 1] {
            shape(ellipse(point(24 * side, 8), 7 * unit, 11 * unit), hairColor)
            let knot = point(23 * side, -3)
            shape(polygon([knot, point(17 * side, -8), point(17 * side, 2)]), scarfColor)
            shape(polygon([knot, point(29 * side, -8), point(29 * side, 2)]), scarfColor)
            shape(circle(knot, 2 * unit), scarfColor)
        }
    }

    private func drawHair(point: (CGFloat, CGFloat) -> CGPoint) {
        var fringe = Path()
        fringe.move(to: point(-21, -16))
        fringe.addLine(to: point(21, -16))
        fringe.addLine(to: point(20, -7))
        fringe.addQuadCurve(to: point(8, -9), control: point(15, -13))
        fringe.addQuadCurve(to: point(-3, -8), control: point(3, -14))
        fringe.addQuadCurve(to: point(-14, -9), control: point(-9, -14))
        fringe.addQuadCurve(to: point(-21, -5), control: point(-19, -11))
        fringe.closeSubpath()
        shape(fringe, hairColor)
        guard kind == .girl else {
            // Short side tufts so the boy's hair peeks out under the hat.
            shape(polygon([point(-21, -15), point(-22, -1), point(-18, -5), point(-16, -12)]), hairColor)
            shape(polygon([point(21, -15), point(22, -1), point(18, -5), point(16, -12)]), hairColor)
            return
        }
        shape(polygon([point(-22, -14), point(-24, 9), point(-18, 7), point(-17, -8)]), hairColor)
        shape(polygon([point(22, -14), point(24, 9), point(18, 7), point(17, -8)]), hairColor)
    }

    private func drawFace(point: (CGFloat, CGFloat) -> CGPoint, unit: CGFloat) {
        for side: CGFloat in [-1, 1] {
            context.fill(ellipse(point(7.5 * side, 3), 2.6 * unit, 3.2 * unit), with: .color(Colors.outline.color))
            context.fill(circle(point(7.5 * side + 0.9, 1.8), 0.95 * unit), with: .color(Colors.white.color))
            context.fill(ellipse(point(12.5 * side, 9.5), 4 * unit, 2.4 * unit), with: .color(Colors.cheek.color))
        }
        var smile = Path()
        smile.move(to: point(-5, 10))
        smile.addQuadCurve(to: point(5, 10), control: point(0, 15.5))
        context.stroke(smile, with: .color(Colors.outline.color), style: StrokeStyle(lineWidth: 1.9 * unit, lineCap: .round))
    }

    private func drawHat(point: (CGFloat, CGFloat) -> CGPoint, unit: CGFloat) {
        shape(ellipse(point(0, -15), 30 * unit, 6 * unit), Colors.hatBrim)
        var dome = Path()
        dome.move(to: point(-21, -15))
        dome.addCurve(to: point(21, -15), control1: point(-21, -43), control2: point(21, -43))
        dome.closeSubpath()
        shape(dome, Colors.hat)
        var band = Path()
        band.move(to: point(-21, -15))
        band.addLine(to: point(21, -15))
        band.addLine(to: point(20.2, -20.5))
        band.addQuadCurve(to: point(-20.2, -20.5), control: point(0, -22.5))
        band.closeSubpath()
        shape(band, Colors.hatBand)
        shape(circle(point(0, -29), 2.6 * unit), Colors.brass)
    }

    // MARK: - Path helpers

    func shape(_ path: Path, _ fill: RGBAColor) {
        context.fill(path, with: .color(fill.color))
        context.stroke(path, with: .color(Colors.outline.color),
                       style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
    }

    func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        ellipse(center, radius, radius)
    }

    func ellipse(_ center: CGPoint, _ radiusX: CGFloat, _ radiusY: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radiusX, y: center.y - radiusY, width: radiusX * 2, height: radiusY * 2))
    }

    func roundedRect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius)
    }

    func polygon(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    func sparkle(center: CGPoint, size: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: center.x, y: center.y - size))
        path.addQuadCurve(to: CGPoint(x: center.x + size, y: center.y), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + size), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x - size, y: center.y), control: center)
        path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - size), control: center)
        return path
    }
}

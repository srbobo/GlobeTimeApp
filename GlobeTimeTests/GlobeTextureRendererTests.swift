import XCTest
@testable import GlobeTime

final class GlobeTextureRendererTests: XCTestCase {
    private static let bitmap: TextureBitmap = {
        do {
            return try GlobeTextureRenderer.render(atlas: TestAtlas.shared, width: 1024)
        } catch {
            fatalError("render failed: \(error)")
        }
    }()

    private func assertClose(_ color: RGBAColor, _ expected: RGBAColor, tolerance: Double = 0.03, _ message: String = "",
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(color.red, expected.red, accuracy: tolerance, message, file: file, line: line)
        XCTAssertEqual(color.green, expected.green, accuracy: tolerance, message, file: file, line: line)
        XCTAssertEqual(color.blue, expected.blue, accuracy: tolerance, message, file: file, line: line)
    }

    func testBitmapHasTwoToOneAspect() {
        XCTAssertEqual(GlobeTextureRendererTests.bitmap.width, 1024)
        XCTAssertEqual(GlobeTextureRendererTests.bitmap.height, 512)
        XCTAssertEqual(GlobeTextureRendererTests.bitmap.rgba.count, 1024 * 512 * 4)
    }

    func testOceanIsPaintedOceanBlue() {
        let color = GlobeTextureRendererTests.bitmap.color(at: Spots.midPacific)
        XCTAssertGreaterThan(color.blue, color.red, "ocean should be blue")
        XCTAssertGreaterThan(color.blue, 0.85)
    }

    func testLandIsPaintedWithTheCountrysPaletteColor() throws {
        let usa = try XCTUnwrap(TestAtlas.shared.countries.first { $0.id == "country-usa" })
        assertClose(GlobeTextureRendererTests.bitmap.color(at: Spots.kansas), Palette.landColor(index: usa.colorIndex), "Kansas")
        let australia = try XCTUnwrap(TestAtlas.shared.countries.first { $0.id == "country-aus" })
        let outback = GeoCoordinate(latitude: -25, longitude: 134)
        assertClose(GlobeTextureRendererTests.bitmap.color(at: outback), Palette.landColor(index: australia.colorIndex), "Australia")
    }

    func testNorthIsAtTheTopOfTheImage() {
        // Antarctica fills the bottom rows; the top rows are Arctic Ocean (blue).
        let bottom = GlobeTextureRendererTests.bitmap.pixel(x: 512, y: 510)
        let top = GlobeTextureRendererTests.bitmap.pixel(x: 512, y: 2)
        XCTAssertGreaterThan(top.blue, top.red, "Arctic Ocean at the top")
        XCTAssertLessThan(abs(bottom.blue - bottom.red), 0.3, "Antarctica (pastel land) at the bottom")
    }

    func testCGImageCreation() {
        let image = GlobeTextureRendererTests.bitmap.makeCGImage()
        XCTAssertEqual(image?.width, 1024)
        XCTAssertEqual(image?.height, 512)
    }

    func testTinyWidthIsClampedToAMinimum() throws {
        let bitmap = try GlobeTextureRenderer.render(atlas: TestAtlas.shared, width: 8)
        XCTAssertEqual(bitmap.width, 64)
        XCTAssertEqual(bitmap.height, 32)
    }

    func testPaletteHelpers() {
        XCTAssertEqual(Palette.landColor(index: -1), Palette.land[Palette.land.count - 1])
        XCTAssertEqual(Palette.landColor(index: Palette.land.count), Palette.land[0])
        XCTAssertEqual(RGBAColor(hex: 0xFF8000).red, 1, accuracy: 1e-9)
        XCTAssertEqual(RGBAColor(hex: 0xFF8000).green, 128.0 / 255.0, accuracy: 1e-9)
        XCTAssertEqual(RGBAColor(hex: 0xFF8000).blue, 0, accuracy: 1e-9)
        XCTAssertGreaterThan(RGBAColor(hex: 0xFFFFFF).luminance, RGBAColor(hex: 0x4A3B5C).luminance)
        for level in GeoLevel.allCases {
            XCTAssertGreaterThan(Palette.chipColor(for: level).luminance, 0.6, "chips stay pastel for \(level)")
        }
    }
}

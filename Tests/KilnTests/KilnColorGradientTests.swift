import SwiftUI
import XCTest
@testable import Kiln

/// `color.gradient` draws what compiled SwiftUI draws, as a background, a fill and a view.
@MainActor
final class KilnColorGradientTests: XCTestCase {
    private func pixels(_ view: some View) -> [UInt8]? {
        let image = ImageRenderer(content: view.frame(width: 20, height: 40).background(Color.white)).cgImage
        return (image?.dataProvider?.data as Data?).map { [UInt8]($0) }
    }

    func testColorGradientMatchesSwiftUI() throws {
        let blue = Color(red: 0.11, green: 0.24, blue: 1.0)
        let expected = try XCTUnwrap(pixels(Rectangle().fill(blue.gradient)))
        XCTAssertNotEqual(expected, pixels(blue), "the gradient has to be visible for this to mean anything")
        for body in ["Color.clear.background(blue.gradient)", "Rectangle().fill(blue.gradient)", "ZStack { blue.gradient }", "Color.clear.background { blue.gradient }"] {
            let code = """
            import SwiftUI
            let blue = Color(red: 0.11, green: 0.24, blue: 1.0)
            struct ContentView: View { var body: some View { \(body) } }
            """
            let result = Kiln.run(code)
            XCTAssertEqual(result.errors, [])
            XCTAssertEqual(pixels(try XCTUnwrap(result.view)), expected, body)
        }
    }

    func testAColorWithoutGradientStaysPlain() throws {
        let expected = try XCTUnwrap(pixels(Color(red: 0.11, green: 0.24, blue: 1.0)))
        for body in ["Color.clear.background(blue)", "Rectangle().fill(blue)", "ZStack { blue }"] {
            let code = """
            import SwiftUI
            let blue = Color(red: 0.11, green: 0.24, blue: 1.0)
            struct ContentView: View { var body: some View { \(body) } }
            """
            XCTAssertEqual(pixels(try XCTUnwrap(Kiln.run(code).view)), expected, body)
        }
    }
}

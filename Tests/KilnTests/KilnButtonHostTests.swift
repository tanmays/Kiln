import SwiftUI
import XCTest
@testable import Kiln

/// A host that draws a program's buttons itself (a widget) keeps each button's
/// id and presses it later, in a process that never drew the program.
@MainActor
final class KilnButtonHostTests: XCTestCase {
    private let tracker = """
    import SwiftUI

    struct StepButton: View {
        let delta: Int
        @AppStorage("glasses") private var glasses = 0
        var body: some View {
            Button { glasses = max(0, glasses + delta) } label: { Image(systemName: delta > 0 ? "plus" : "minus") }
        }
    }

    struct ContentView: View {
        @AppStorage("glasses") private var glasses = 0
        @AppStorage("done") private var done = ""
        var body: some View {
            VStack {
                Text("\\(glasses) of 8")
                HStack { StepButton(delta: -1); StepButton(delta: 1) }
                ForEach(["tea", "walk"], id: \\.self) { item in
                    Button { done = item } label: { Image(systemName: "circle") }
                }
                Button("Reset") { glasses = 0 }
            }
        }
    }
    """

    /// The ids a host is handed when the program is drawn with `data`.
    private func buttonIDs(data: KilnSessionData) -> [String] {
        let session = KilnNetworkSession(data: data, onChange: { _ in }, onStorageLimit: {}, approve: { _ in false })
        defer { session.cancel() }
        var ids: [String] = []
        let view = Kiln.run(tracker, network: session).view?.kilnButtons { button in
            ids.append(button.id)
            return nil
        }
        _ = ImageRenderer(content: view.frame(width: 320, height: 320)).cgImage
        return ids
    }

    private func press(_ id: String, data: KilnSessionData) -> KilnSessionData {
        var saved = data
        let session = KilnNetworkSession(data: data, onChange: { saved = $0 }, onStorageLimit: {}, approve: { _ in false })
        defer { session.cancel() }
        XCTAssertTrue(Kiln.press(button: id, in: tracker, size: CGSize(width: 320, height: 320), network: session))
        return saved
    }

    func testEveryButtonHasItsOwnIDAndKeepsItAcrossDraws() {
        let first = buttonIDs(data: KilnSessionData())
        XCTAssertEqual(Set(first).count, 5, "two hosted views, two rows and a titled button: \\(first)")
        XCTAssertEqual(Set(first), Set(buttonIDs(data: KilnSessionData())))
    }

    func testPressingAnIDChangesWhatTheSessionSaves() throws {
        let ids = Array(Set(buttonIDs(data: KilnSessionData()))).sorted()
        var counts: [Int] = []
        var picked: [String] = []
        for id in ids {
            // Start from two glasses so the minus button shows an effect too.
            var data = KilnSessionData()
            for _ in 0..<2 {
                let plus = try XCTUnwrap(ids.first { press($0, data: KilnSessionData()).values["kiln.app.glasses"] == .integer(1) })
                data = press(plus, data: data)
            }
            let after = press(id, data: data)
            if case .integer(let count)? = after.values["kiln.app.glasses"] { counts.append(count) }
            if case .text(let item)? = after.values["kiln.app.done"] { picked.append(item) }
        }
        XCTAssertEqual(counts.sorted(), [0, 1, 2, 2, 3], "minus, reset and plus each did their own thing")
        XCTAssertEqual(picked.sorted(), ["tea", "walk"], "each row's button pressed its own row")
    }

    func testAnUnknownIDPressesNothing() {
        var changed = false
        let session = KilnNetworkSession(data: KilnSessionData(), onChange: { _ in changed = true }, onStorageLimit: {}, approve: { _ in false })
        defer { session.cancel() }
        XCTAssertFalse(Kiln.press(button: "/9#1#Gone", in: tracker, size: CGSize(width: 320, height: 320), network: session))
        XCTAssertFalse(changed)
    }
}

import XCTest
@testable import LifeDashboard

/// Smoke tests for the app shell: the navigation matches the web app
/// (Heute · To-dos · Woche · Profil) and the theme matches `main.css`.
final class AppShellTests: XCTestCase {
    func testTabLabelsMatchWebNavigation() {
        XCTAssertEqual(AppTab.allCases.map(\.label), ["Heute", "To-dos", "Woche", "Profil"])
    }

    func testThemeColorsMatchMainCss() {
        let ui = UIColor(Theme.ColorToken.bg)
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        ui.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        XCTAssertEqual(Int(red * 255), 243) // #f3f1ea
        XCTAssertEqual(Int(green * 255), 241)
        XCTAssertEqual(Int(blue * 255), 234)
    }

    func testDisplayFontIsRegistered() {
        XCTAssertTrue(UIFont(name: "Space Grotesk", size: 16) != nil,
                      "Space Grotesk must be bundled and registered via UIAppFonts")
    }
}

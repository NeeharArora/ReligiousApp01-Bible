import XCTest

/// Does what a person does: opens the widget list, searches for the app, adds
/// the widget and taps it. It drives the Home Screen, not the app.
@MainActor
final class WidgetGalleryTest: XCTestCase {
  private lazy var home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
  private lazy var app = XCUIApplication(bundleIdentifier: "com.dailybible4u.app")
  private let appName = "Daily Bible 4u"
  private var step = 0

  func test1WidgetIsInTheListAndOpensTheApp() throws {
    continueAfterFailure = false
    app.terminate()
    XCUIDevice.shared.press(.home)
    sleep(1)

    // The page with the app has free room below it.
    let icon = home.icons[appName].firstMatch
    for _ in 0..<4 where !(icon.exists && icon.isHittable) { home.swipeLeft() }
    picture("home")
    try need(icon, "The app is not on the Home Screen")

    // Touching free room starts the editing.
    let edit = home.buttons["Edit"].firstMatch
    for height in [0.62, 0.5, 0.75] where !edit.exists {
      home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: height)).press(forDuration: 2)
      _ = edit.waitForExistence(timeout: 4)
    }
    picture("editing")
    if edit.exists { edit.tap() }  // iOS 17 has the button for adding right here.
    let add = home.buttons["Add Widget"].firstMatch
    try need(add, "No button Add Widget")
    add.tap()

    // The App Library behind the list has a search field of its own.
    let search = home.searchFields.matching(NSPredicate(format: "identifier != 'dewey-search-field'")).firstMatch
    try need(search, "The widget list did not open", 20)
    sleep(3)  // Until the list has slid up. A tap before that is lost.
    picture("list")
    for _ in 0..<4 {
      search.tap()
      if home.keyboards.firstMatch.waitForExistence(timeout: 4) { break }
    }
    search.typeText("Daily Bible")
    let matches = home.descendants(matching: .any).matching(
      NSPredicate(format: "label BEGINSWITH %@ AND elementType != %lu", appName, XCUIElement.ElementType.icon.rawValue)
    )
    // The list is filled in the background after an app is installed.
    let end = Date(timeIntervalSinceNow: 60)
    var result: XCUIElement?
    while result == nil && Date() < end {
      result = matches.allElementsBoundByIndex.first { $0.isHittable }
      if result == nil { sleep(2) }
    }
    picture("search")
    guard let found = result else { return try fail("The app is not in the widget list") }
    found.tap()

    let about = home.staticTexts["A Bible verse on your Home Screen or Lock Screen."].firstMatch
    try need(about, "The widget's page did not open")
    sleep(3)  // Until the preview is drawn.
    picture("widget-page")
    let buttons = home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'"))
    guard let addThis = buttons.allElementsBoundByIndex.first(where: { $0.isHittable }) else { return try fail("The widget can't be added") }
    addThis.tap()
    sleep(3)
    let done = home.buttons["Done"].firstMatch
    if done.waitForExistence(timeout: 5) { done.tap() } else { XCUIDevice.shared.press(.home) }
    sleep(5)
    picture("added")

    let large = home.icons.allElementsBoundByIndex.first {
      $0.frame.width > 120 && $0.isHittable && $0.label.contains(appName)
    }
    guard let widget = large else { return try fail("The widget is not on the Home Screen") }

    widget.press(forDuration: 1.5)
    let change = home.buttons["Edit Widget"].firstMatch
    try need(change, "The widget has no choices")
    change.tap()
    let topic = home.descendants(matching: .any)
      .matching(NSPredicate(format: "label BEGINSWITH 'Topic'")).firstMatch
    try need(topic, "The widget's choices did not open")
    sleep(1)
    picture("choices")
    XCUIDevice.shared.press(.home)
    sleep(2)

    widget.tap()
    guard app.wait(for: .runningForeground, timeout: 30) else {
      return try fail("A tap on the widget did not open the app")
    }
    sleep(8)
    picture("opened")
  }

  /// Adds the widget near the clock, as a person does on the Lock Screen.
  /// Runs last, because it ends in the Lock Screen's editor.
  func test2WidgetCanBeAddedToTheLockScreen() throws {
    continueAfterFailure = false
    app.terminate()
    let lock = NSSelectorFromString("pressLockButton")
    XCUIDevice.shared.perform(lock)
    sleep(3)
    XCUIDevice.shared.perform(lock)  // Wakes the screen again.
    sleep(2)
    picture("locked")
    let middle = home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
    let customize = home.buttons["Customize"].firstMatch
    for _ in 0..<3 where !customize.exists {
      middle.press(forDuration: 2)
      _ = customize.waitForExistence(timeout: 6)
    }
    picture("customize")
    try need(customize, "The Lock Screen can't be customized")
    customize.tap()
    sleep(3)
    picture("which-screen")
    let board = XCUIApplication(bundleIdentifier: "com.apple.PosterBoard")
    let places = [home, board]
    // The editor's parts never count as hittable, so they are tapped by place.
    func inSight(_ element: XCUIElement) -> Bool {
      let frame = element.frame
      return !frame.isEmpty && home.frame.contains(CGPoint(x: frame.midX, y: frame.midY))
    }
    func tap(_ element: XCUIElement) {
      home.coordinate(withNormalizedOffset: .zero)
        .withOffset(CGVector(dx: element.frame.midX, dy: element.frame.midY)).tap()
    }
    func find(_ words: String) -> XCUIElement? {
      let end = Date(timeIntervalSinceNow: 20)
      while Date() < end {
        for place in places where place.exists {
          let all = place.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@", words)).allElementsBoundByIndex
          if let element = all.first(where: inSight) { return element }
        }
        sleep(2)
      }
      return nil
    }
    func see(_ problem: String) throws -> Never {
      picture("problem")
      for place in places where place.exists {
        for line in place.debugDescription.split(separator: "\n") where line.contains("label:") {
          print("SEEN", line.trimmingCharacters(in: .whitespaces).prefix(170))
        }
      }
      XCTFail(problem)
      throw XCTSkip(problem)
    }
    guard let add = find("Add Widget") else { try see("No place for widgets") }
    tap(add)
    sleep(4)
    picture("lock-list")
    for _ in 0..<5 {
      let seen = places.contains { place in
        place.exists && place.descendants(matching: .any)
          .matching(NSPredicate(format: "label BEGINSWITH %@", appName)).allElementsBoundByIndex
          .contains(where: inSight)
      }
      if seen { break }
      home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).press(
        forDuration: 0.1, thenDragTo: home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)))
      sleep(1)
    }
    guard let row = find(appName) else { try see("The app is not in the Lock Screen's list") }
    tap(row)
    sleep(4)
    picture("lock-sizes")
    guard let widget = find("Verse") else { try see("The app has no Lock Screen widgets") }
    tap(widget)
    sleep(4)
    picture("lock-added")

    let close = home.buttons["Close"].firstMatch
    if close.exists { tap(close) }
    sleep(2)
    picture("lock-closed")
    let done = home.buttons["Done"].firstMatch
    if done.exists { tap(done) }
    sleep(4)
    picture("lock-done")
  }

  private func need(_ element: XCUIElement, _ problem: String, _ seconds: Double = 10) throws {
    if !element.waitForExistence(timeout: seconds) { try fail(problem) }
  }

  private func fail(_ problem: String) throws {
    picture("problem")
    for line in home.debugDescription.split(separator: "\n") where line.contains("label:") {
      print("SEEN", line.trimmingCharacters(in: .whitespaces).prefix(170))
    }
    XCTFail(problem)
    throw XCTSkip(problem)
  }

  private func picture(_ name: String) {
    step += 1
    print("STEP \(step) \(name)")
    guard let folder = ProcessInfo.processInfo.environment["PICTURES"] else { return }
    try? XCUIScreen.main.screenshot().pngRepresentation
      .write(to: URL(fileURLWithPath: "\(folder)/\(step)-\(name).png"))
  }
}

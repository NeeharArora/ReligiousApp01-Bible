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
    try openWidgetPage()
    try addShownWidget()
    picture("added")

    guard let widget = widgets().first else { return try fail("The widget is not on the Home Screen") }

    // Chosen after the widget was added, so this also shows that it follows.
    try chooseEveryMinute()
    XCUIDevice.shared.press(.home)
    sleep(3)
    try watchVerses("home")

    try openChoices(of: widget)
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

  /// Not a check: sets up a Home Screen for the App Store pictures, with two
  /// small widgets for one topic each below a wide one for all.
  func test3StorePictures() throws {
    continueAfterFailure = false
    try chooseEveryMinute()
    // Each new widget goes to the top and moves the others on.
    for isWide in [false, false, true] {
      try openWidgetPage(touching: [0.75, 0.68, 0.62])
      if isWide {
        let left = home.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.55))
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
          .press(forDuration: 0.05, thenDragTo: left)
        sleep(4)
        picture("wide-page")
      }
      try addShownWidget()
      picture("added")
    }
    let small = widgets().filter { $0.frame.width < home.frame.width * 0.6 }
    for (widget, topic) in zip(small, ["Hope", "Peace"]) {
      try openChoices(of: widget)
      let row = home.descendants(matching: .any)
        .matching(NSPredicate(format: "label BEGINSWITH 'Topic'")).firstMatch.frame
      // Only the blue value at the right end opens the list, not the name.
      home.coordinate(withNormalizedOffset: .zero)
        .withOffset(CGVector(dx: home.frame.width * 0.78, dy: row.midY)).tap()
      sleep(3)
      picture("topics")
      let choice = home.descendants(matching: .any)
        .matching(NSPredicate(format: "label == %@", topic)).allElementsBoundByIndex.last { $0.isHittable }
      guard let choice else { return try fail("The list of topics did not open") }
      choice.tap()
      sleep(3)
      picture("topic-\(topic.lowercased())")
      XCUIDevice.shared.press(.home)
      sleep(3)
    }
    for _ in 0..<6 {
      picture("store-home")
      sleep(60)
    }
  }

  /// From the Home Screen to the app's page in the list of widgets. [heights]
  /// are the places to touch until the editing starts.
  private func openWidgetPage(touching heights: [Double] = [0.62, 0.5, 0.75]) throws {
    XCUIDevice.shared.press(.home)
    sleep(3)

    // The page with the app has free room below it. `isHittable` can end the
    // test here while the pages still move, so the place of the icon counts.
    let icon = home.icons[appName].firstMatch
    for _ in 0..<4 {
      if icon.exists, icon.frame.width > 0, home.frame.contains(icon.frame) { break }
      home.swipeLeft()
      sleep(1)
    }
    picture("home")
    try need(icon, "The app is not on the Home Screen")

    // Touching free room starts the editing.
    let edit = home.buttons["Edit"].firstMatch
    for height in heights where !edit.exists {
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
  }

  private func addShownWidget() throws {
    let buttons = home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'"))
    guard let addThis = buttons.allElementsBoundByIndex.first(where: { $0.isHittable }) else { return try fail("The widget can't be added") }
    addThis.tap()
    sleep(3)
    let done = home.buttons["Done"].firstMatch
    if done.waitForExistence(timeout: 5) { done.tap() } else { XCUIDevice.shared.press(.home) }
    sleep(5)
  }

  /// The app's widgets on this page of the Home Screen.
  private func widgets() -> [XCUIElement] {
    home.icons.allElementsBoundByIndex.filter {
      $0.frame.width > 120 && $0.isHittable && $0.label.contains(appName)
    }
  }

  private func openChoices(of widget: XCUIElement) throws {
    widget.press(forDuration: 1.5)
    let change = home.buttons["Edit Widget"].firstMatch
    try need(change, "The widget has no choices")
    change.tap()
    let topic = home.descendants(matching: .any)
      .matching(NSPredicate(format: "label BEGINSWITH 'Topic'")).firstMatch
    try need(topic, "The widget's choices did not open", 90)
    sleep(1)
  }

  /// Adds the widget near the clock, as a person does on the Lock Screen.
  /// Runs last, because it ends in the Lock Screen's editor.
  func test2WidgetCanBeAddedToTheLockScreen() throws {
    continueAfterFailure = false
    try chooseEveryMinute()
    XCUIDevice.shared.press(.home)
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
    func parts() {
      for place in places where place.exists {
        for line in place.debugDescription.split(separator: "\n") where line.contains("label:") {
          print("SEEN", line.trimmingCharacters(in: .whitespaces).prefix(170))
        }
      }
    }
    func see(_ problem: String) throws -> Never {
      picture("problem")
      parts()
      XCTFail(problem)
      throw XCTSkip(problem)
    }
    // A slow Mac can lose a tap, so the box is tapped until the list is there.
    var row: XCUIElement?
    for _ in 0..<3 where row == nil {
      guard let add = find("Add Widget") else { try see("No place for widgets") }
      tap(add)
      sleep(5)
      picture("lock-list")
      row = find(appName)
    }
    guard let row else { try see("The app is not in the Lock Screen's list") }
    tap(row)
    guard let title = find("Bible verse on your Home Screen") else {
      try see("The app has no Lock Screen widgets")
    }
    let below = title.frame.maxY
    sleep(25)  // Until the previews are drawn.
    picture("lock-sizes")
    parts()

    // The wide one is to the right of the circle, below the text.
    for part in [0.6, 0.28] {
      home.coordinate(withNormalizedOffset: .zero)
        .withOffset(CGVector(dx: home.frame.width * part, dy: below + 115)).tap()
      sleep(10)
    }
    picture("lock-added")
    if let close = find("close") { tap(close) }
    sleep(3)
    // A tap outside closes the list, and only then is there a button Done.
    home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.41)).tap()
    sleep(3)
    picture("lock-closed")
    let done = home.buttons["Done"].firstMatch
    if done.exists { tap(done) }
    sleep(5)
    picture("lock-done")
    XCUIDevice.shared.press(.home)
    sleep(2)
    XCUIDevice.shared.perform(lock)
    sleep(3)
    XCUIDevice.shared.perform(lock)
    sleep(4)
    picture("lock-screen")
    try watchVerses("lock") {
      // The screen may have gone dark. Two presses always end with a lit one.
      XCUIDevice.shared.perform(lock)
      sleep(1)
      if self.reference() == nil {
        XCUIDevice.shared.perform(lock)
        sleep(1)
      }
    }
  }

  /// Goes through the menu of the app, as a person does.
  private func chooseEveryMinute() throws {
    // From the start, because it may still be open on another screen.
    app.terminate()
    app.launch()
    guard app.wait(for: .runningForeground, timeout: 30) else { return try fail("The app did not open") }
    sleep(8)
    for name in ["Menu", "Widget verse changes", "Every minute"] {
      let part = app.descendants(matching: .any)
        .matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
      if !part.waitForExistence(timeout: 20) {
        print(app.debugDescription.prefix(6000))
        return try fail("The app has no \(name)")
      }
      part.tap()
      sleep(3)
    }
    picture("every-minute")
  }

  /// The place of the verse that a widget shows, such as "John 14:27".
  private func reference() -> String? {
    let place = "(?s).*[A-Z][a-z]+ [0-9]+:[0-9]+.*"
    let found = home.descendants(matching: .any)
      .matching(NSPredicate(format: "label MATCHES %@", place)).allElementsBoundByIndex
    for element in found {
      if let range = element.label.range(
        of: "([1-3] )?[A-Z][a-z]+ [0-9]+:[0-9]+", options: .regularExpression)
      { return String(element.label[range]) }
    }
    return nil
  }

  /// Reads the widget for five minutes. The verse must change nearly each minute.
  private func watchVerses(_ name: String, wake: () -> Void = {}) throws {
    var seen: [String] = []
    let end = Date(timeIntervalSinceNow: 5 * 60)
    let clock = DateFormatter()
    clock.dateFormat = "HH:mm:ss"
    while Date() < end {
      var now = reference()
      if now == nil {
        wake()
        now = reference()
      }
      if let now, now != seen.last {
        seen.append(now)
        print("STEP \(name) widget \(clock.string(from: Date())) \(now)")
        picture("\(name)-verse")
      }
      sleep(5)
    }
    // Five minutes hold four or five changes. One may come late.
    if Set(seen).count < 4 { try fail("The \(name) widget showed only \(seen)") }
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

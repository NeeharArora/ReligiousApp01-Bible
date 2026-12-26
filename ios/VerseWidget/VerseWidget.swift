import AppIntents
import SwiftUI
import WidgetKit

/// Must match `appGroup` in `widget_bridge.dart` and both entitlements files.
private let appGroup = "group.com.dailybible4u.app"

// MARK: - Choices in "Edit Widget"

enum BibleChoice: String, AppEnum {
  case app, web, bsb

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Bible"
  static var caseDisplayRepresentations: [BibleChoice: DisplayRepresentation] = [
    .app: "Same as the app",
    .web: "World English Bible",
    .bsb: "Berean Standard Bible",
  ]
}

enum TopicChoice: String, AppEnum {
  case app, all, peace, hope, strength, love, faith, comfort, wisdom, forgiveness, praise, guidance

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Topic"
  static var caseDisplayRepresentations: [TopicChoice: DisplayRepresentation] = [
    .app: "Same as the app",
    .all: "All topics",
    .peace: "Peace",
    .hope: "Hope",
    .strength: "Strength",
    .love: "Love",
    .faith: "Faith",
    .comfort: "Comfort",
    .wisdom: "Wisdom",
    .forgiveness: "Forgiveness",
    .praise: "Praise",
    .guidance: "Guidance",
  ]
}

enum ColorChoice: String, AppEnum {
  case app
  case mixed, glass, easter, cathedral
  case purple, gold, blue, white, crimson, sky, green, rose, midnight, sand

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Color"
  static var caseDisplayRepresentations: [ColorChoice: DisplayRepresentation] = [
    .app: "Same as the app",
    .mixed: "Church year",
    .glass: "Stained glass",
    .easter: "Easter morning",
    .cathedral: "Cathedral",
    .purple: "Violet",
    .gold: "Gold",
    .blue: "Marian blue",
    .white: "White",
    .crimson: "Crimson",
    .sky: "Sky",
    .green: "Green",
    .rose: "Rose",
    .midnight: "Black",
    .sand: "Sand",
  ]
}

enum IntervalChoice: String, AppEnum {
  case app, minute, fiveMinutes, quarter, halfHour, hour, day

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "New verse"
  static var caseDisplayRepresentations: [IntervalChoice: DisplayRepresentation] = [
    .app: "Same as the app",
    .minute: "Every minute",
    .fiveMinutes: "Every 5 minutes",
    .quarter: "Every 15 minutes",
    .halfHour: "Every 30 minutes",
    .hour: "Every hour",
    .day: "Once a day",
  ]

  /// Missing for the choice made in the app.
  var minutes: Int? {
    switch self {
    case .app: nil
    case .minute: 1
    case .fiveMinutes: 5
    case .quarter: 15
    case .halfHour: 30
    case .hour: 60
    case .day: VersePicker.wholeDay
    }
  }
}

struct VerseWidgetIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Verse"
  static var description = IntentDescription("Choose what the verse widget shows.")

  @Parameter(title: "Bible", default: .app) var bible: BibleChoice
  @Parameter(title: "Topic", default: .app) var topic: TopicChoice
  @Parameter(title: "Color", default: .app) var color: ColorChoice
  /// Not named `pace` like the choice before it, which widgets already on a
  /// Home Screen have kept as "once a day".
  @Parameter(title: "New verse", default: .app) var interval: IntervalChoice
}

// MARK: - Content

struct WidgetVerse: Decodable {
  let id: String
  let ref: String
  let topic: String
  let web: String
  let bsb: String
  /// The place in the order in which verses open for free.
  let free: Int

  static let all: [WidgetVerse] = {
    guard let url = Bundle.main.url(forResource: "verses", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let verses = try? JSONDecoder().decode([WidgetVerse].self, from: data)
    else { return [] }
    return verses
  }()
}

/// What the app shares with the widget.
struct SharedChoices {
  let bible: String
  let bibleLabel: String
  let topic: String
  let theme: String
  /// How many minutes each verse stays, as chosen in the app.
  let interval: Int
  /// Until then the person's own choices count. Before the trial this is
  /// `distantPast`, and after the purchase it is `distantFuture`.
  let openUntil: Date
  /// The day the app was first opened. Missing until then.
  let firstDay: Int?
  /// The highest number of free verses so far.
  let freeCount: Int
  /// Texts by verse id, when the app uses a downloaded Bible.
  let texts: [String: String]

  static func load() -> SharedChoices {
    let store = UserDefaults(suiteName: appGroup)
    let texts = store?.string(forKey: "texts")
      .flatMap { try? JSONDecoder().decode([String: String].self, from: Data($0.utf8)) }
    return SharedChoices(
      bible: store?.string(forKey: "bible") ?? "web",
      bibleLabel: store?.string(forKey: "bible_label") ?? "WEB",
      topic: store?.string(forKey: "topic") ?? "all",
      theme: store?.string(forKey: "theme") ?? "mixed",
      interval: max(1, store?.object(forKey: "interval") as? Int ?? VersePicker.usualInterval),
      openUntil: end(store?.string(forKey: "open_until")),
      firstDay: store?.object(forKey: "first_day") as? Int,
      freeCount: store?.object(forKey: "free_count") as? Int ?? VersePicker.freeAtStart,
      texts: texts ?? [:])
  }

  /// "daily" before the trial, "always" once bought, or the trial's last second.
  private static func end(_ value: String?) -> Date {
    if value == "always" { return .distantFuture }
    guard let value, let seconds = TimeInterval(value) else { return .distantPast }
    return Date(timeIntervalSince1970: seconds)
  }
}

struct VerseEntry: TimelineEntry {
  let date: Date
  let id: String
  let text: String
  let reference: String
  let bible: String
  let theme: WidgetTheme

  /// Short enough for the circle, such as John and 14:27, or 1 Cor and 13:4.
  var shortReference: (book: String, verse: String) {
    guard let space = reference.lastIndex(of: " ") else { return ("", reference) }
    let book = reference[..<space]
    let verse = reference[reference.index(after: space)...]
    let length = book.count <= 6 ? book.count : book.first?.isNumber == true ? 5 : 3
    return (String(book.prefix(length)), String(verse))
  }

  /// Opens this verse in the app. The plugin only reads links with `homeWidget`.
  var link: URL? { URL(string: "verseapp://verse?id=\(id)&homeWidget") }

  static let sample = VerseEntry(
    date: .now, id: "PSA-23-1", text: "The LORD is my shepherd; I shall lack nothing.",
    reference: "Psalm 23:1", bible: "WEB", theme: .sample)
}

enum VersePicker {
  /// The same number as in content.dart.
  static let freeAtStart = 10
  /// The same numbers as in app_state.dart, in minutes.
  static let usualInterval = 60
  static let wholeDay = 1440

  /// The number of days since 1970 on the person's own calendar.
  static func localDay(_ date: Date, calendar: Calendar) -> Int {
    localMinute(date, calendar: calendar) / wholeDay
  }

  static func localMinute(_ date: Date, calendar: Calendar) -> Int {
    let offset = calendar.timeZone.secondsFromGMT(for: date)
    return Int(floor((date.timeIntervalSince1970 + Double(offset)) / 60))
  }

  /// The same rule as `dailyIndex` in content.dart. Change both together.
  static func turnIndex(_ turn: Int, _ length: Int) -> Int {
    (turn * 37) % length
  }

  /// The free verses in turn. With one verse a day it is the newest one, by the
  /// same rule as `dailyVerse` in app_state.dart, where the rank also chooses
  /// the color. Change both together.
  static func freeVerse(
    _ turn: Int, daily: Bool, on day: Int, shared: SharedChoices, verses: [WidgetVerse]
  ) -> WidgetVerse {
    let days = max(0, day - (shared.firstDay ?? day))
    let opened = max(shared.freeCount, freeAtStart + days)
    if opened > verses.count { return verses[turnIndex(turn, verses.count)] }
    let rank = !daily ? turn % opened : opened == freeAtStart ? 0 : opened - 1
    return verses.first { $0.free == rank } ?? verses[0]
  }

  static func entry(
    at date: Date, intent: VerseWidgetIntent, shared: SharedChoices, calendar: Calendar = .current
  ) -> VerseEntry {
    let verses = WidgetVerse.all
    guard !verses.isEmpty else { return .sample }
    let color = intent.color == .app ? shared.theme : intent.color.rawValue

    let minutes = interval(intent, shared)
    let turns = turn(date, every: minutes, calendar: calendar)

    let verse: WidgetVerse
    let position: Int
    if date < shared.openUntil {
      let topic = intent.topic == .app ? shared.topic : intent.topic.rawValue
      let matching = topic == "all" ? [] : verses.filter { $0.topic == topic }
      let pool = matching.isEmpty ? verses : matching
      verse = pool[turnIndex(turns, pool.count)]
      // The color it has under "For you", which a tap on the widget opens.
      position = verses.firstIndex { $0.id == verse.id } ?? 0
    } else {
      verse = freeVerse(
        turns, daily: minutes == wholeDay, on: localDay(date, calendar: calendar),
        shared: shared, verses: verses)
      position = verse.free
    }

    let bible = intent.bible == .app ? shared.bible : intent.bible.rawValue
    let text: String
    let label: String
    if bible == "bsb" {
      (text, label) = (verse.bsb, "BSB")
    } else if bible != "web", let downloaded = shared.texts[verse.id] {
      (text, label) = (downloaded, shared.bibleLabel)
    } else {
      (text, label) = (verse.web, "WEB")
    }
    return VerseEntry(
      date: date, id: verse.id, text: text, reference: verse.ref, bible: label,
      theme: .named(color, position: position))
  }

  static func interval(_ intent: VerseWidgetIntent, _ shared: SharedChoices) -> Int {
    intent.interval.minutes ?? shared.interval
  }

  /// Counts up each time the verse changes. It follows the person's clock, so
  /// that every widget changes at the same moment and to the same verse.
  static func turn(_ date: Date, every minutes: Int, calendar: Calendar) -> Int {
    localMinute(date, calendar: calendar) / minutes
  }

  /// Enough for two hours of a new verse every minute. All of these are drawn
  /// at once, and iPhone stops a widget that takes longer than 30 seconds.
  static let mostEntries = 120

  /// When the widget should next change: each turn, and when Premium ends.
  static func dates(
    from now: Date, intent: VerseWidgetIntent, shared: SharedChoices, calendar: Calendar = .current
  ) -> [Date] {
    let minutes = interval(intent, shared)
    let end = calendar.date(byAdding: .day, value: 2, to: now) ?? now
    var dates = [now]
    var date = now
    while dates.count < mostEntries {
      let this = turn(date, every: minutes, calendar: calendar)
      let offset = calendar.timeZone.secondsFromGMT(for: date)
      let next = Date(timeIntervalSince1970: Double((this + 1) * minutes * 60 - offset))
      if next > end && dates.count > 1 { break }
      // On the day the clocks go back, the same turn can come again.
      if turn(next, every: minutes, calendar: calendar) != this { dates.append(next) }
      date = next
    }
    if let last = dates.last, shared.openUntil > now && shared.openUntil < last {
      dates.append(shared.openUntil)
    }
    return dates.sorted()
  }
}

struct VerseProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> VerseEntry { .sample }

  func snapshot(for intent: VerseWidgetIntent, in context: Context) async -> VerseEntry {
    VersePicker.entry(at: .now, intent: intent, shared: .load())
  }

  func timeline(for intent: VerseWidgetIntent, in context: Context) async -> Timeline<VerseEntry> {
    let shared = SharedChoices.load()
    let entries = VersePicker.dates(from: .now, intent: intent, shared: shared)
      .map { VersePicker.entry(at: $0, intent: intent, shared: shared) }
    // Asked for halfway, because iPhone may take its time to answer and the
    // verse would stand still after the last entry.
    return Timeline(entries: entries, policy: .after(entries[entries.count / 2].date))
  }
}

// MARK: - Appearance

/// The same colors as `card_theme.dart`. Change both together.
struct WidgetTheme {
  let top: Color
  let bottom: Color
  let ink: Color
  let accent: Color

  private static let colors: [String: WidgetTheme] = [
    "purple": .init(0x553486, 0x3A2168, 0xFFFFFF, 0xEBDCA8),
    "gold": .init(0xF4D680, 0xE2B44F, 0x2B1D04, 0x4A3002),
    "blue": .init(0x2A5298, 0x17356E, 0xFFFFFF, 0xD3E3FF),
    "white": .init(0xFFFFFF, 0xF7F1E4, 0x1D1D1F, 0x6E4E08),
    "crimson": .init(0xA3283B, 0x741526, 0xFFFFFF, 0xFFDDC8),
    "sky": .init(0xD3E6F7, 0xADCEEA, 0x10263D, 0x173D61),
    "green": .init(0x235C43, 0x174434, 0xFFFFFF, 0xF0E2AE),
    "rose": .init(0xF6DADA, 0xE8BABC, 0x3A1418, 0x6B1F28),
    "midnight": .init(0x262833, 0x0D0E14, 0xFFFFFF, 0xE5C476),
    "sand": .init(0xECE0CB, 0xD9C6A6, 0x2E2212, 0x573A10),
  ]

  private static let palettes: [String: [String]] = [
    "mixed": [
      "purple", "gold", "blue", "white", "crimson", "sky", "green", "rose", "midnight", "sand",
    ],
    "glass": [
      "blue", "crimson", "gold", "green", "purple",
    ],
    "easter": [
      "white", "gold", "sky", "rose", "sand",
    ],
    "cathedral": [
      "midnight", "gold", "purple", "sand", "crimson",
    ],
  ]

  static let sample = colors["purple"]!

  /// The same rule as `themeAt` in card_theme.dart.
  static func named(_ choice: String, position: Int) -> WidgetTheme {
    if let color = colors[choice] { return color }
    let ids = palettes[choice] ?? palettes["mixed"]!
    return colors[ids[position % ids.count]] ?? sample
  }

  private init(_ top: UInt32, _ bottom: UInt32, _ ink: UInt32, _ accent: UInt32) {
    func color(_ hex: UInt32) -> Color {
      Color(
        red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
        blue: Double(hex & 0xFF) / 255)
    }
    self.top = color(top)
    self.bottom = color(bottom)
    self.ink = color(ink)
    self.accent = color(accent)
  }
}

/// The Lock Screen draws these in one color of its own, so they have no theme.
struct LockScreenVerseView: View {
  @Environment(\.widgetFamily) private var family
  let entry: VerseEntry

  var body: some View {
    content
      .widgetURL(entry.link)
      .containerBackground(for: .widget) { Color.clear }
  }

  @ViewBuilder private var content: some View {
    switch family {
    case .accessoryInline:
      Label(entry.reference, systemImage: "book.closed.fill")
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        VStack(spacing: 0) {
          Image(systemName: "book.closed.fill").font(.system(size: 13))
          Text(entry.shortReference.book).font(.system(size: 12, weight: .bold))
          Text(entry.shortReference.verse).font(.system(size: 12, weight: .semibold))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(5)
      }
      .accessibilityElement()
      .accessibilityLabel(entry.reference)
    default:
      VStack(alignment: .leading, spacing: 1) {
        Text(entry.reference)
          .font(.system(size: 13, weight: .bold))
          .widgetAccentable()
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        // A long verse ends in dots. A tap opens all of it.
        Text(entry.text)
          .font(.system(size: 14, weight: .medium))
          .multilineTextAlignment(.leading)
          .minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
  }
}

struct VerseWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: VerseEntry

  private var textSize: CGFloat {
    switch family {
    case .systemLarge: 28
    case .systemMedium: 20
    default: 16
    }
  }

  var body: some View {
    switch family {
    case .accessoryInline, .accessoryCircular, .accessoryRectangular:
      LockScreenVerseView(entry: entry)
    default:
      card
    }
  }

  private var card: some View {
    VStack(alignment: .leading, spacing: family == .systemLarge ? 14 : 6) {
      Text(entry.text)
        .font(.system(size: textSize, weight: .bold))
        .foregroundStyle(entry.theme.ink)
        .multilineTextAlignment(.leading)
        .minimumScaleFactor(0.5)
      Spacer(minLength: 0)
      Text(family == .systemSmall ? entry.reference : "\(entry.reference) · \(entry.bible)")
        .font(.system(size: family == .systemLarge ? 17 : 12, weight: .semibold))
        .foregroundStyle(entry.theme.accent)
        // On a tinted Home Screen the reference takes the person's tint.
        .widgetAccentable()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .widgetURL(entry.link)
    .containerBackground(for: .widget) {
      LinearGradient(
        colors: [entry.theme.top, entry.theme.bottom], startPoint: .top, endPoint: .bottom)
    }
  }
}

@main
struct VerseWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "VerseWidget", intent: VerseWidgetIntent.self, provider: VerseProvider()
    ) { entry in
      VerseWidgetView(entry: entry)
    }
    .configurationDisplayName("Verse")
    .description("A Bible verse on your Home Screen or Lock Screen.")
    .supportedFamilies([
      .systemSmall, .systemMedium, .systemLarge,
      .accessoryRectangular, .accessoryCircular, .accessoryInline,
    ])
  }
}

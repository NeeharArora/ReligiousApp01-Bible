import AppIntents
import SwiftUI
import WidgetKit

/// Must match `appGroup` in `widget_bridge.dart` and both entitlements files.
private let appGroup = "group.com.example.verseApp"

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
  case app, purple, gold, blue, crimson, white

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Color"
  static var caseDisplayRepresentations: [ColorChoice: DisplayRepresentation] = [
    .app: "Same as the app",
    .purple: "Royal purple",
    .gold: "Gold",
    .blue: "Deep blue",
    .crimson: "Crimson",
    .white: "White and gold",
  ]
}

enum PaceChoice: String, AppEnum {
  case hourly, twiceDaily, daily

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "New verse"
  static var caseDisplayRepresentations: [PaceChoice: DisplayRepresentation] = [
    .hourly: "Every hour",
    .twiceDaily: "Twice a day",
    .daily: "Once a day",
  ]

  var hours: Int {
    switch self {
    case .hourly: 1
    case .twiceDaily: 12
    case .daily: 24
    }
  }
}

struct VerseWidgetIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Verse"
  static var description = IntentDescription("Choose what the verse widget shows.")

  @Parameter(title: "Bible", default: .app) var bible: BibleChoice
  @Parameter(title: "Topic", default: .app) var topic: TopicChoice
  @Parameter(title: "Color", default: .app) var color: ColorChoice
  @Parameter(title: "New verse", default: .daily) var pace: PaceChoice
}

// MARK: - Content

struct WidgetVerse: Decodable {
  let id: String
  let ref: String
  let topic: String
  let web: String
  let bsb: String

  static let all: [WidgetVerse] = {
    guard let url = Bundle.main.url(forResource: "verses", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let verses = try? JSONDecoder().decode([WidgetVerse].self, from: data)
    else { return [] }
    return verses
  }()
}

/// The choices the app shares with the widget.
struct SharedChoices {
  let bible: String
  let bibleLabel: String
  let topic: String
  let theme: String
  /// When full access ends. `distantPast` means only the daily verse is open.
  let openUntil: Date
  /// Texts by verse id, when the app uses a downloaded Bible.
  let texts: [String: String]

  static func load() -> SharedChoices {
    let store = UserDefaults(suiteName: appGroup)
    let until = store?.string(forKey: "open_until")
    let openUntil: Date
    if until == "always" {
      openUntil = .distantFuture
    } else if let seconds = until.flatMap(TimeInterval.init), seconds > 0 {
      openUntil = Date(timeIntervalSince1970: seconds)
    } else {
      openUntil = .distantPast
    }
    let texts = store?.string(forKey: "texts")
      .flatMap { try? JSONDecoder().decode([String: String].self, from: Data($0.utf8)) }
    return SharedChoices(
      bible: store?.string(forKey: "bible") ?? "web",
      bibleLabel: store?.string(forKey: "bible_label") ?? "WEB",
      topic: store?.string(forKey: "topic") ?? "all",
      theme: store?.string(forKey: "theme") ?? "purple",
      openUntil: openUntil,
      texts: texts ?? [:])
  }
}

struct VerseEntry: TimelineEntry {
  let date: Date
  let id: String
  let text: String
  let reference: String
  let bible: String
  let theme: WidgetTheme

  /// Opens this verse in the app. The plugin only reads links with `homeWidget`.
  var link: URL? { URL(string: "verseapp://verse?id=\(id)&homeWidget") }

  static let sample = VerseEntry(
    date: .now, id: "PSA-23-1", text: "The LORD is my shepherd; I shall lack nothing.",
    reference: "Psalm 23:1", bible: "WEB", theme: .named("purple"))
}

enum VersePicker {
  /// The number of days since 1970 on the person's own calendar.
  static func localDay(_ date: Date, calendar: Calendar) -> Int {
    localHour(date, calendar: calendar) / 24
  }

  static func localHour(_ date: Date, calendar: Calendar) -> Int {
    let offset = calendar.timeZone.secondsFromGMT(for: date)
    return Int(floor((date.timeIntervalSince1970 + Double(offset)) / 3600))
  }

  static func entry(
    at date: Date, intent: VerseWidgetIntent, shared: SharedChoices, calendar: Calendar = .current
  ) -> VerseEntry {
    let verses = WidgetVerse.all
    guard !verses.isEmpty else { return .sample }
    let isOpen = date < shared.openUntil

    // Without access the widget shows the app's free daily verse. It never
    // mentions payment, because App Store rule 4.4 forbids that in widgets.
    let topic = intent.topic == .app ? shared.topic : intent.topic.rawValue
    var pool = verses
    if isOpen && topic != "all" {
      let matching = verses.filter { $0.topic == topic }
      if !matching.isEmpty { pool = matching }
    }
    let hours = isOpen ? intent.pace.hours : 24
    let turn = localHour(date, calendar: calendar) / hours
    // The same rule as `dailyIndex` in content.dart. Change both together.
    let verse = pool[(turn * 37) % pool.count]

    let bible = isOpen && intent.bible != .app ? intent.bible.rawValue : shared.bible
    let text: String
    let label: String
    if bible == "bsb" {
      (text, label) = (verse.bsb, "BSB")
    } else if bible != "web", let downloaded = shared.texts[verse.id] {
      (text, label) = (downloaded, shared.bibleLabel)
    } else {
      (text, label) = (verse.web, "WEB")
    }
    let theme = isOpen && intent.color != .app ? intent.color.rawValue : shared.theme
    return VerseEntry(
      date: date, id: verse.id, text: text, reference: verse.ref, bible: label,
      theme: .named(theme))
  }

  /// When the widget should next change: each turn, and when the trial ends.
  static func dates(
    from now: Date, intent: VerseWidgetIntent, shared: SharedChoices, calendar: Calendar = .current
  ) -> [Date] {
    var dates = [now]
    let end = calendar.date(byAdding: .day, value: 2, to: now) ?? now
    var next = calendar.nextDate(
      after: now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime)
    while let hour = next, hour < end {
      let hours = hour < shared.openUntil ? intent.pace.hours : 24
      if localHour(hour, calendar: calendar) % hours == 0 { dates.append(hour) }
      next = calendar.date(byAdding: .hour, value: 1, to: hour)
    }
    if shared.openUntil > now && shared.openUntil < end { dates.append(shared.openUntil) }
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
    return Timeline(entries: entries, policy: .atEnd)
  }
}

// MARK: - Appearance

/// The same colors as `card_theme.dart`. Change both together.
struct WidgetTheme {
  let top: Color
  let bottom: Color
  let ink: Color
  let accent: Color

  static func named(_ id: String) -> WidgetTheme {
    switch id {
    case "gold": .init(0xF0D48A, 0xC79A3B, 0x2E1E05, 0x5E3F08)
    case "blue": .init(0x1F4480, 0x0B1B3A, 0xF6F4EC, 0xE0C077)
    case "crimson": .init(0x8E1B2C, 0x430A14, 0xFCF3EA, 0xEBC884)
    case "white": .init(0xFFFFFF, 0xF5ECD8, 0x33270F, 0x8A6414)
    default: .init(0x4B2A7B, 0x24103F, 0xFBF6EA, 0xE3C278)
    }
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
    VStack(spacing: family == .systemLarge ? 14 : 6) {
      Spacer(minLength: 0)
      Text(entry.text)
        .font(.system(size: textSize, design: .serif))
        .foregroundStyle(entry.theme.ink)
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.5)
      Spacer(minLength: 0)
      Text(family == .systemSmall ? entry.reference : "\(entry.reference) · \(entry.bible)")
        .font(.system(size: family == .systemLarge ? 17 : 12, weight: .semibold, design: .serif))
        .foregroundStyle(entry.theme.accent)
        // On a tinted Home Screen the reference takes the person's tint.
        .widgetAccentable()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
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
    .description("A Bible verse on your Home Screen.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
  }
}

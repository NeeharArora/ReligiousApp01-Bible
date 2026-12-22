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
  /// Before the trial, only the app's verse of the day is shown.
  let dailyOnly: Bool
  /// When the trial ends. `distantFuture` means the app does not lock.
  let openUntil: Date
  /// Texts by verse id, when the app uses a downloaded Bible.
  let texts: [String: String]

  static func load() -> SharedChoices {
    let store = UserDefaults(suiteName: appGroup)
    // "daily" before the trial, "always" once bought, or the trial's last second.
    let until = store?.string(forKey: "open_until") ?? "daily"
    let openUntil = TimeInterval(until).map { Date(timeIntervalSince1970: $0) } ?? .distantFuture
    let texts = store?.string(forKey: "texts")
      .flatMap { try? JSONDecoder().decode([String: String].self, from: Data($0.utf8)) }
    return SharedChoices(
      bible: store?.string(forKey: "bible") ?? "web",
      bibleLabel: store?.string(forKey: "bible_label") ?? "WEB",
      topic: store?.string(forKey: "topic") ?? "all",
      theme: store?.string(forKey: "theme") ?? "mixed",
      dailyOnly: until == "daily",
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

  /// Shown when the app is locked. It never mentions payment, because App
  /// Store rule 4.4 forbids that in widgets.
  static func closed(at date: Date, theme: WidgetTheme) -> VerseEntry {
    VerseEntry(
      date: date, id: "", text: "Open the app to read today’s verse.", reference: "", bible: "",
      theme: theme)
  }

  static let sample = VerseEntry(
    date: .now, id: "PSA-23-1", text: "The LORD is my shepherd; I shall lack nothing.",
    reference: "Psalm 23:1", bible: "WEB", theme: .sample)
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
    let color = intent.color == .app ? shared.theme : intent.color.rawValue
    guard date < shared.openUntil else {
      return .closed(at: date, theme: .named(color, position: 0))
    }

    let ownTopic = intent.topic == .app ? shared.topic : intent.topic.rawValue
    let topic = shared.dailyOnly ? "all" : ownTopic
    let matching = topic == "all" ? [] : verses.filter { $0.topic == topic }
    let pool = matching.isEmpty ? verses : matching
    let hours = shared.dailyOnly ? 24 : intent.pace.hours
    let turn = localHour(date, calendar: calendar) / hours
    // The same rule as `dailyIndex` in content.dart. Change both together.
    let position = (turn * 37) % pool.count
    let verse = pool[position]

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

  /// When the widget should next change: each turn, and when the trial ends.
  static func dates(
    from now: Date, intent: VerseWidgetIntent, shared: SharedChoices, calendar: Calendar = .current
  ) -> [Date] {
    var dates = [now]
    let hours = shared.dailyOnly ? 24 : intent.pace.hours
    let end = calendar.date(byAdding: .day, value: 2, to: now) ?? now
    var next = calendar.nextDate(
      after: now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime)
    while let hour = next, hour < min(end, shared.openUntil) {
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
    // A locked widget stays as it is. The app reloads it after a purchase.
    return Timeline(entries: entries, policy: shared.openUntil > .now ? .atEnd : .never)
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
    VStack(alignment: .leading, spacing: family == .systemLarge ? 14 : 6) {
      Text(entry.text)
        .font(.system(size: textSize, weight: .bold))
        .foregroundStyle(entry.theme.ink)
        .multilineTextAlignment(.leading)
        .minimumScaleFactor(0.5)
      Spacer(minLength: 0)
      Text(family == .systemSmall || entry.bible.isEmpty ? entry.reference : "\(entry.reference) · \(entry.bible)")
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
    .description("A Bible verse on your Home Screen.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
  }
}

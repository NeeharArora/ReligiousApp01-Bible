import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/data/bible.dart';
import 'package:verse_app/src/data/books.dart';
import 'package:verse_app/src/data/content.dart';
import 'package:verse_app/src/services/bible_store.dart';
import 'package:verse_app/src/services/widget_bridge.dart';
import 'package:verse_app/src/ui/card_theme.dart';
import 'package:verse_app/src/ui/settings_screen.dart';

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => now = DateTime(2026, 12, 25, 9));

  test(
    'every card has text in both built-in Bibles, a note and a topic',
    () async {
      final verses = await loadVerses(rootBundle);
      expect(verses, hasLength(300));
      expect({for (final v in verses) v.id}, hasLength(300));
      for (final info in bibleCatalog.where((b) => b.isBuiltIn)) {
        final bible = Bible.parse(
          await rootBundle.loadString('assets/bibles/${info.id}.json'),
        );
        for (final v in verses) {
          expect(
            bible.text(v.book, v.chapter, v.number),
            isNotNull,
            reason: '${info.id} ${v.reference}',
          );
        }
      }
      for (final v in verses) {
        expect(topics, contains(v.topic));
        expect(v.note.split(' ').length, inInclusiveRange(60, 100));
      }
    },
  );

  test('both built-in Bibles are complete', () async {
    for (final info in bibleCatalog.where((b) => b.isBuiltIn)) {
      final bible = Bible.parse(
        await rootBundle.loadString('assets/bibles/${info.id}.json'),
      );
      var chapters = 0, words = 0, empty = 0;
      for (final book in bookNames.keys) {
        final count = bible.chapterCount(book);
        expect(count, greaterThan(0), reason: '${info.id} $book');
        chapters += count;
        for (var c = 1; c <= count; c++) {
          final verses = bible.chapter(book, c);
          words += verses.join(' ').split(' ').length;
          empty += verses.where((v) => v.isEmpty).length;
        }
      }
      expect(chapters, 1189);
      expect(words, greaterThan(650000));
      // Verses that are not in the oldest manuscripts are left out.
      expect(empty, lessThan(20));
      expect(bible.psalmTitle(3), contains('Absalom'));
      // Lines and paragraphs never change a word.
      var poetry = 0;
      for (final book in bookNames.keys) {
        for (var c = 1; c <= bible.chapterCount(book); c++) {
          for (final (i, words) in bible.chapter(book, c).indexed) {
            final lines = bible.lines(book, c, i + 1);
            expect(
              lines.map((l) => l.text).join().replaceAll(' ', ''),
              words.replaceAll(' ', ''),
              reason: '${info.id} $book $c:${i + 1}',
            );
            if (words.isNotEmpty) {
              expect(lines.every((l) => l.text.isNotEmpty), isTrue);
            }
            if (lines.any((l) => l.indent > 0)) poetry++;
          }
        }
      }
      expect(poetry, info.id == 'web' ? 7153 : 8181);
    }
  });

  test('saved verses last, newest first, in any Bible', () async {
    final app = await makeApp();
    await app.state.toggleSaved('JHN-3-16');
    await app.state.toggleSaved('ROM-14-24');
    expect(
      [for (final p in app.state.saved) p.reference],
      ['Romans 14:24', 'John 3:16'],
    );
    // The Berean Bible prints Romans 14:24-26 at 16:25-27.
    await app.state.setBible(bibleInfo('bsb'));
    final place = app.state.saved.first;
    expect(app.state.textAt(place).text, contains('able to strengthen you'));
    expect(app.state.textAt(place).source.id, 'bsb');
    expect(app.state.placeInBible(place).id, 'ROM-16-25');
    await app.state.toggleSaved('JHN-3-16');
    expect(app.state.saved, hasLength(1));
  });

  test('printed lines keep every word', () {
    final bible = Bible.parse(
      jsonEncode({
        'books': {
          'PSA': [
            ['He said, “Sing to God—sing praises.”', 'Selah.', 'Amen.'],
          ],
        },
        'layout': {
          'PSA 1:1': [0, 0, 0, 0, 9, 1, 1, 22, 2, 0],
          'PSA 1:2': [1],
        },
      }),
    );
    expect(bible.lines('PSA', 1, 1), [
      (text: 'He said,', indent: 0, gapBefore: false),
      (text: '“Sing to God—', indent: 1, gapBefore: true),
      (text: 'sing praises.”', indent: 2, gapBefore: false),
    ]);
    expect(bible.lines('PSA', 1, 2), [
      (text: 'Selah.', indent: 0, gapBefore: true),
    ]);
    expect(bible.lines('PSA', 1, 3), [
      (text: 'Amen.', indent: 0, gapBefore: false),
    ]);
  });

  test('switching Bibles quickly keeps the last choice', () async {
    final app = await makeApp();
    final slow = app.state.setBible(bibleInfo('bsb'));
    await app.state.setBible(bibleInfo('web'));
    await slow;
    final john = app.state.verses.firstWhere((v) => v.id == 'JHN-3-16');
    expect(app.state.bible.id, 'web');
    expect(app.state.textOf(john).text, contains('only born Son'));
  });

  test('every place in one built-in Bible can be shown in the other', () async {
    final app = await makeApp();
    final blank = <String>[];
    for (final (from, to) in [('bsb', 'web'), ('web', 'bsb')]) {
      await app.state.setBible(bibleInfo(from));
      final source = app.state.openBible;
      await app.state.setBible(bibleInfo(to));
      for (final book in bookNames.keys) {
        for (var c = 1; c <= source.chapterCount(book); c++) {
          for (final (i, text) in source.chapter(book, c).indexed) {
            final place = VersePlace(book, c, i + 1);
            if (text.isEmpty || app.state.textAt(place).text.isNotEmpty) {
              continue;
            }
            blank.add('$to ${place.id}');
          }
        }
      }
    }
    expect(blank, isEmpty);
  });

  test('a card completes what a verse leaves open', () {
    expect(cardText('for we walk,'), '…for we walk…');
    expect(cardText('“Come to me. I will give.'), '“Come to me. I will give.”');
    expect(cardText('you go by.”'), '“…you go by.”');
    expect(cardText('and give you peace.’'), '‘…and give you peace.’');
    expect(
      cardText('High places. For the music director, on my strings.'),
      'High places.',
    );
    expect(cardText('Jesus wept.'), 'Jesus wept.');
  });

  test('the widget carries the same verses in the same order', () async {
    final verses = await loadVerses(rootBundle);
    final widget = jsonDecode(
      File('ios/VerseWidget/verses.json').readAsStringSync(),
    ) as List;
    expect([for (final w in widget) w['id']], [for (final v in verses) v.id]);
    // The widget's texts come from tool/card_text.py, the cards' from Dart.
    final app = await makeApp();
    for (final id in ['web', 'bsb']) {
      await app.state.setBible(bibleInfo(id));
      expect(
        [for (final w in widget) w[id]],
        [for (final v in verses) app.state.textOf(v).text],
      );
    }
  });

  group('the widget by itself', () {
    // VerseWidget.swift can't run here, so `_WidgetRule` repeats its lines.
    Future<void> compare(TestApp app, int days) async {
      await app.state.setWidgetInterval(wholeDay);
      // From here on the widget knows only this. The app isn't opened again.
      final sent = app.widgets.published.last;
      final rule = _WidgetRule(sent, _carried(sent.usesWholeBible));
      final start = now;
      for (var day = 0; day <= days; day++) {
        now = DateTime(start.year, start.month, start.day + day, 8);
        final (:id, :position) = rule.entry(now);
        final verse = app.state.dailyVerse;
        expect(id, verse.id, reason: 'day $day');
        expect(
          themeAt(app.state.color, position),
          app.state.lookOf(verse).theme,
          reason: 'day $day',
        );
      }
      now = start;
    }

    test('shows the verse of the day', () async {
      for (final verses in ['whole', 'picked']) {
        final app = await makeApp(saved: {'theme': 'glass', 'verses': verses});
        await compare(app, 320);
      }
    });

    test('forgets a topic chosen in an earlier version', () async {
      final app = await makeApp(saved: {'topic': 'peace'});
      // The app has no such choice any more: today's verse is from all topics.
      expect(app.widgets.published.last.topic, allTopics);
    });

    test('shows all verses before the app was opened', () {
      for (final whole in [true, false]) {
        final carried = _carried(whole);
        final rule = _WidgetRule(null, carried, wholeBible: whole);
        expect({
          for (var h = 0; h < carried.length; h++)
            rule.entry(DateTime.utc(2026, 12, 25, h)).id,
        }, hasLength(carried.length));
      }
    });

    for (final minutes in [1, 5, 15, 30, 60, 95]) {
      test('changes every $minutes minutes', () async {
        final app = await makeApp();
        await app.state.setWidgetInterval(minutes);
        final sent = app.widgets.published.last;
        expect(sent.interval, minutes);
        final rule = _WidgetRule(sent, _carried(sent.usesWholeBible));
        // From a moment at which a new verse begins, within one day.
        final day = DateTime.utc(now.year, now.month, now.day);
        final past = day.difference(DateTime.utc(1970)).inMinutes % minutes;
        final start = DateTime(
          now.year,
          now.month,
          now.day,
        ).add(Duration(minutes: (minutes - past) % minutes));
        final shown = <String>[];
        for (var turn = 0; turn * minutes < 1200 && turn < 300; turn++) {
          final from = start.add(Duration(minutes: turn * minutes));
          final to = from.add(Duration(minutes: minutes, seconds: -1));
          expect(rule.entry(from).id, rule.entry(to).id);
          shown.add(rule.entry(from).id);
        }
        expect(shown.length, greaterThan(5));
        expect(shown.toSet(), hasLength(shown.length), reason: 'repeats');
      });
    }

    test('keeps the chosen time, and starts with an hour', () async {
      final app = await makeApp();
      expect(app.widgets.published.last.interval, usualInterval);
      await app.state.setWidgetInterval(135);
      expect(app.widgets.published.last.interval, 135);
      final again = await makeApp(saved: {'widget_interval': 135});
      expect(again.state.widgetInterval, 135);
    });

    test('has the rules that the comparison repeats', () {
      final swift = File('ios/VerseWidget/VerseWidget.swift')
          .readAsStringSync();
      for (final line in [
        'let appGroup = "$appGroup"',
        '(turn * 37) % length',
        'static let usualInterval = $usualInterval',
        'static let wholeDay = $wholeDay',
        'localMinute(date, calendar: calendar) / minutes',
        'let verse = whole ?? pool[turnIndex(turns, pool.count)]',
        'topic == "all" && shared.usesWholeBible ? WholeBible.shared.verse(turns)',
        'from: data[lines[turn % lines.count]]',
        'store?.string(forKey: "verses") != "picked"',
        'let pool = matching.isEmpty ? verses : matching',
        'store?.object(forKey: "interval") as? Int ?? VersePicker.usualInterval',
        r'let position = whole?.place ?? verses.firstIndex { $0.id == verse.id } ?? 0',
      ]) {
        expect(swift, contains(line));
      }
      // App Store rule 4.4: nothing is sold in a widget.
      expect(
        swift.toLowerCase(),
        isNot(matches(RegExp('"[^"]*(buy|price|unlock|coffee|premium)'))),
      );
    });
  });

  test('the daily verse changes each day and repeats only after all', () {
    final seen = {
      for (var i = 0; i < 300; i++) dailyIndex(DateTime(2026, 1, 1 + i), 300),
    };
    expect(seen, hasLength(300));
    expect(
      dailyIndex(DateTime(2026, 5, 5, 0, 1), 300),
      dailyIndex(DateTime(2026, 5, 5, 23, 59), 300),
    );
    // VerseWidget.swift must give the same answer for this date.
    expect(dailyIndex(DateTime(2026, 12, 25), 300), 20812 * 37 % 300);
  });

  group('the whole Bible', () {
    test('leaves out only the listed verses, and explains the rest', () async {
      final app = await makeApp();
      final whole = app.state.whole;
      final off = {
        for (final line in File('content/left_out.txt').readAsLinesSync())
          if (line.startsWith('X '))
            line.substring(2).replaceAll(RegExp('[ :]'), '-'),
      };
      final bible = app.state.openBible;
      final all = {
        for (final book in bookNames.keys)
          for (var c = 1; c <= bible.chapterCount(book); c++)
            for (final (i, text) in bible.chapter(book, c).indexed)
              if (text.isNotEmpty) '$book-$c-${i + 1}',
      };
      expect({for (final v in whole.verses) v.id}, all.difference(off));
      expect(whole.verses.length, greaterThan(28000));
      for (final v in whole.verses) {
        expect(v.note.length, greaterThan(100), reason: v.id);
        if (v.passage case (final first, final last)) {
          expect(v.number, inInclusiveRange(first, last), reason: v.id);
        }
      }
      // The picked verses keep their own notes and topics.
      for (final v in app.state.verses) {
        expect(whole[v.id], same(v));
      }
      expect(whole['1SA-3-10']!.label, 'History');
      expect(whole['1SA-3-10']!.passage, isNotNull);
    });

    test('shows every verse once, over many openings', () async {
      final app = await makeApp();
      final state = app.state;
      final total = state.whole.verses.length;
      expect(state.feed(allTopics).toSet(), hasLength(total));
      final seen = <String>{};
      for (var opening = 0; opening < 5; opening++) {
        now = now.add(const Duration(days: 1));
        final feed = state.feed(allTopics);
        expect(feed.first, state.dailyVerse);
        for (final v in feed.skip(1).take(10)) {
          expect(seen.add(v.id), isTrue, reason: v.id);
          await state.passed(v);
        }
      }
    });

    test('gives the widgets only whole, calm sentences', () async {
      final off = {
        for (final line in File('content/left_out.txt').readAsLinesSync())
          line.substring(2).replaceAll(RegExp('[ :]'), '-'),
      };
      final app = await makeApp();
      final lines = _carried(true);
      expect(lines.length, greaterThan(2500));
      for (final line in lines) {
        final verse = app.state.whole[line['id'] as String]!;
        expect(off, isNot(contains(verse.id)));
        expect(line['web'], app.state.textOf(verse).text);
        expect(line['ref'], verse.reference);
        expect(line['place'], app.state.whole.placeOf(verse));
        if (verse.topic.isEmpty) {
          expect(line['web'], isNot(contains('…')), reason: verse.id);
        }
      }
    });

    test('can be swapped for the picked verses', () async {
      final app = await makeApp();
      await app.state.setUsesWholeBible(false);
      expect(app.widgets.published.last.usesWholeBible, isFalse);
      expect(app.state.feed(allTopics), hasLength(300));
      expect(app.state.dailyVerse.topic, isNotEmpty);
    });

    test('remembers a place in each book', () async {
      final app = await makeApp();
      final whole = app.state.whole;
      for (final id in ['GEN-1-1', 'PSA-3-2', 'GEN-2-4']) {
        await app.state.setBookPlace(whole[id]!);
      }
      expect(
        [for (final v in app.state.bookPlaces) v.id],
        ['PSA-3-2', 'GEN-2-4'],
      );
    });
  });

  test('everything is open, also after an earlier version', () async {
    final app = await makeApp(
      saved: {
        'first_day': 20800,
        'free_count': 12,
        'premium_until': 1,
        'saved': ['JHN-3-16'],
      },
    );
    expect(app.state.feed(allTopics).length, greaterThan(28000));
    expect(app.state.feed(allTopics).first, app.state.dailyVerse);
    expect(app.state.isSaved('JHN-3-16'), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'saved', 'bible'});
  });

  test('the published privacy policy matches the one in the app', () {
    final page = File('docs/privacy-policy.md').readAsStringSync();
    for (final (title, body) in privacyPolicy) {
      expect(page, contains('## $title\n\n$body'));
    }
  });

  group('downloads', () {
    final kjv = bibleInfo('kjv');
    final file = File('downloads/kjv.json');

    test(
      'a downloaded Bible is used, sent to the widget and removable',
      () async {
        final app = await makeApp(
          client: MockClient.streaming((request, _) async {
            expect(request.url.toString(), 'https://bibles.test/kjv.json');
            return http.StreamedResponse(file.openRead(), 200);
          }),
        );
        await app.state.downloadBible(kjv);
        await app.state.setBible(kjv);
        final john = app.state.verses.firstWhere((v) => v.id == 'JHN-3-16');
        expect(app.state.textOf(john).text, contains('only begotten Son'));
        expect(app.widgets.published.last.downloadedTexts, hasLength(300));

        await app.state.removeBible(kjv);
        expect(app.state.bible.id, defaultBibleId);
        expect(app.state.textOf(john).text, contains('only born Son'));
        expect(app.widgets.published.last.downloadedTexts, isNull);
      },
      skip: !file.existsSync(),
    );

    test('a damaged file is refused', () async {
      final app = await makeApp(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      await expectLater(
        app.state.downloadBible(kjv),
        throwsA(isA<DownloadException>()),
      );
      expect(app.state.bibles.isInstalled(kjv), isFalse);
      expect(app.state.downloadProgress(kjv), isNull);
    });

    test('a broken saved Bible falls back to the default', () async {
      final app = await makeApp();
      File('${app.directory.path}/kjv.json').writeAsStringSync('{broken');
      await app.state.setBible(kjv);
      expect(app.state.bible.id, defaultBibleId);
      expect(app.state.textOf(app.state.verses.first).text, isNotEmpty);
    });
  });

  group('colors', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return (max(x, y) + .05) / (min(x, y) + .05);
    }

    test('text is readable on every color', () {
      for (final t in verseCardThemes) {
        // Text at the top crosses one soft layer of the shapes behind it, and
        // the reference at the bottom crosses up to three.
        for (final (ground, layers) in [(t.top, 1), (t.bottom, 3)]) {
          var shaded = ground;
          for (var i = 0; i <= layers; i++) {
            expect(contrast(t.ink, shaded), greaterThan(4.5), reason: t.id);
            expect(contrast(t.accent, shaded), greaterThan(4.5), reason: t.id);
            shaded = Color.alphaBlend(t.ink.withValues(alpha: .055), shaded);
          }
        }
      }
    });

    test(
      'neighbors differ in every palette, with and without a topic',
      () async {
        final app = await makeApp();
        Future<void> check() async {
          for (final p in cardPalettes) {
            await app.state.setColor(p.id);
            for (final topic in [allTopics, ...topics.keys]) {
              final ids = [
                for (final v in app.state.feed(topic))
                  app.state.lookOf(v, topic: topic).theme.id,
              ];
              for (var i = 1; i < ids.length; i++) {
                if (ids[i] == ids[i - 1]) {
                  fail('${p.id} $topic ${ids.length}: $i');
                }
              }
            }
          }
        }

        final start = now;
        for (final day in [0, 1, 2, 20, 290, 300]) {
          now = start.add(Duration(days: day));
          await check();
        }
      },
    );

    test('the widget has the same colors and palettes', () {
      final swift = File('ios/VerseWidget/VerseWidget.swift')
          .readAsStringSync();
      String hex(Color c) =>
          '0x${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
      for (final t in verseCardThemes) {
        expect(
          swift,
          contains(
            '"${t.id}": .init(${[t.top, t.bottom, t.ink, t.accent].map(hex).join(', ')})',
          ),
        );
        expect(swift, contains('.${t.id}: "${t.name}"'));
      }
      for (final p in cardPalettes) {
        expect(swift, contains(p.themeIds.map((id) => '"$id"').join(', ')));
        expect(swift, contains('.${p.id}: "${p.name}"'));
      }
    });
  });
}

/// The verses inside the widget.
List<dynamic> _carried(bool wholeBible) => wholeBible
    ? [
        for (final line in File(
          'ios/VerseWidget/whole.jsonl',
        ).readAsLinesSync())
          jsonDecode(line),
      ]
    : jsonDecode(File('ios/VerseWidget/verses.json').readAsStringSync())
          as List;

/// `VersePicker` in VerseWidget.swift, line by line, for a widget with the
/// settings it starts with.
class _WidgetRule {
  _WidgetRule(this.shared, this.verses, {bool? wholeBible})
    : wholeBible = wholeBible ?? shared!.usesWholeBible;
  final bool wholeBible;
  final WidgetSnapshot? shared;
  final List<dynamic> verses;

  ({String id, int position}) entry(DateTime date) {
    final minutes = shared?.interval ?? usualInterval;
    final turns =
        (dayNumber(date) * wholeDay + date.hour * 60 + date.minute) ~/ minutes;
    if (wholeBible) {
      final verse = verses[turns % verses.length];
      return (id: verse['id'] as String, position: verse['place'] as int);
    }
    final position = (turns * 37) % verses.length;
    return (id: verses[position]['id'] as String, position: position);
  }
}

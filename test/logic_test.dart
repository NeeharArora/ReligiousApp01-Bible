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
import 'package:verse_app/src/services/access.dart';
import 'package:verse_app/src/services/bible_store.dart';
import 'package:verse_app/src/services/shop.dart';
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
      final carried = jsonDecode(
        File('ios/VerseWidget/verses.json').readAsStringSync(),
      ) as List;
      final rule = _WidgetRule(sent, carried);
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

    test('shows the newest free verse each day', () async {
      final app = await makeApp(saved: {'theme': 'glass'});
      await compare(app, 320);
    });

    test('forgets a topic chosen in an earlier version', () async {
      final app = await makeApp(
        saved: {'topic': 'peace', ...subscribedUntil(DateTime(2027))},
      );
      // The app has no such choice any more: today's verse is from all topics.
      expect(app.widgets.published.last.topic, allTopics);
    });

    test('shows the first free verses before the app was opened', () {
      final carried = jsonDecode(
        File('ios/VerseWidget/verses.json').readAsStringSync(),
      ) as List;
      expect(
        {
          for (var h = 0; h < 10; h++)
            _WidgetRule(
              null,
              carried,
            ).entry(now.add(Duration(hours: h))).position,
        },
        {for (var i = 0; i < freeAtStart; i++) i},
      );
    });

    test('follows a cancelled trial and its end', () async {
      final app = await makeApp();
      now = now.add(const Duration(days: 5));
      await app.access.buy();
      await app.access.manage();
      await compare(app, 30);
    });

    test('keeps everything while a subscription renews unseen', () async {
      final app = await makeApp();
      await app.access.buy();
      final sent = app.widgets.published.last;
      // One more period than the seven free days.
      expect(sent.dailyOnly, isFalse);
      expect(sent.openUntil, now.add(const Duration(days: 38)));
      now = now.add(const Duration(days: 30));
      expect(now.isBefore(sent.openUntil!), isTrue);
      app.access.refresh();
      await pumpEventQueue();
      expect(app.access.level, AccessLevel.premium);
      expect(
        app.widgets.published.last.openUntil,
        app.access.endsAt!.add(const Duration(days: 31)),
      );
    });

    test('follows a purchase, and a clock that is set back', () async {
      final app = await makeApp();
      now = now.add(const Duration(days: 5));
      app.state.access.refresh();
      await pumpEventQueue();
      now = now.subtract(const Duration(days: 2));
      app.state.access.refresh();
      await pumpEventQueue();
      expect(app.state.freeCount, 15);
      await compare(app, 10);
      await app.access.buy();
      await compare(app, 10);
    });

    for (final minutes in [1, 5, 15, 30, 60, 95]) {
      for (final premium in [false, true]) {
        test('changes every $minutes minutes, '
            '${premium ? 'all' : 'free'} verses', () async {
          final app = await makeApp(
            saved: premium ? subscribedUntil(DateTime(2027, 6)) : const {},
          );
          await app.state.setWidgetInterval(minutes);
          final sent = app.widgets.published.last;
          expect(sent.interval, minutes);
          final carried = jsonDecode(
            File('ios/VerseWidget/verses.json').readAsStringSync(),
          ) as List;
          final rule = _WidgetRule(sent, carried);
          final count = premium ? 300 : app.state.freeCount;
          final free = {for (final v in app.state.feed(allTopics)) v.id};
          // From a moment at which a new verse begins, within one day.
          final epoch = DateTime.utc(1970);
          final noon = DateTime.utc(now.year, now.month, now.day, 0);
          final past = noon.difference(epoch).inMinutes % minutes;
          final start = DateTime(
            now.year,
            now.month,
            now.day,
          ).add(Duration(minutes: (minutes - past) % minutes));
          final shown = <String>[];
          for (var turn = 0; turn * minutes < 1200 && turn < count; turn++) {
            final from = start.add(Duration(minutes: turn * minutes));
            final to = from.add(Duration(minutes: minutes, seconds: -1));
            expect(rule.entry(from).id, rule.entry(to).id);
            shown.add(rule.entry(from).id);
          }
          expect(shown.length, greaterThan(5));
          expect(shown.toSet(), hasLength(shown.length), reason: 'repeats');
          if (!premium) expect(free, containsAll(shown));
        });
      }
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
        'static let freeAtStart = $freeAtStart',
        '(turn * 37) % length',
        'if value == "always" { return .distantFuture }',
        'let seconds = TimeInterval(value) else { return .distantPast }',
        'store?.object(forKey: "first_day") as? Int',
        'store?.object(forKey: "free_count") as? Int ?? VersePicker.freeAtStart',
        'let days = max(0, day - (shared.firstDay ?? day))',
        'let opened = max(shared.freeCount, freeAtStart + days)',
        'if opened > verses.count { return verses[turnIndex(turn, verses.count)] }',
        'let rank = !daily ? turn % opened : opened == freeAtStart ? 0 : opened - 1',
        'static let usualInterval = $usualInterval',
        'static let wholeDay = $wholeDay',
        'localMinute(date, calendar: calendar) / minutes',
        'verse = pool[turnIndex(turns, pool.count)]',
        'turns, daily: minutes == wholeDay',
        'store?.object(forKey: "interval") as? Int ?? VersePicker.usualInterval',
        r'verses.first { $0.free == rank }',
        'if date < shared.openUntil {',
        'position = verse.free',
        r'position = verses.firstIndex { $0.id == verse.id } ?? 0',
      ]) {
        expect(swift, contains(line));
      }
      // App Store rule 4.4: nothing is sold in a widget.
      expect(
        swift.toLowerCase(),
        isNot(matches(RegExp('"[^"]*(buy|price|unlock|full app)'))),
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

  group('the subscription', () {
    const day = Duration(days: 1);
    Future<void> pass(TestApp app, Duration time) async {
      now = now.add(time);
      app.access.refresh();
      await pumpEventQueue();
    }

    test('starts free, renews paid, and ends after a cancellation', () async {
      final app = await makeApp();
      final access = app.access;
      final start = now;
      expect(access.level, AccessLevel.free);
      expect((access.isOpen, access.endsAt), (false, null));
      expect(app.widgets.published.last.dailyOnly, isTrue);

      expect(await access.buy(), BuyOutcome.bought);
      expect(access.level, AccessLevel.trial);
      expect(access.endsAt, start.add(day * 7));
      expect(access.willRenew, isTrue);
      expect(app.state.feed(allTopics), hasLength(300));

      await pass(app, day * 7);
      expect(access.level, AccessLevel.premium);
      expect(access.endsAt, DateTime(2027, 2, 1, 9));
      await pass(app, day * 31);
      expect(access.endsAt, DateTime(2027, 3, 1, 9));

      await access.manage();
      expect((access.isOpen, access.willRenew), (true, false));
      expect(app.widgets.published.last.openUntil, access.endsAt);
      now = DateTime(2027, 3, 1, 9);
      expect(access.level, AccessLevel.free);
      expect(access.hasEnded, isTrue);
      await pass(app, day);
      expect(access.isOpen, isFalse);
      expect(app.widgets.published.last.dailyOnly, isTrue);
      expect(app.state.feed(allTopics), hasLength(app.state.freeCount));

      // The second time there is no free period.
      expect((await app.shop.offer()).trial, isNull);
      await access.buy();
      expect(access.level, AccessLevel.premium);
    });

    test('opens without internet until the end, and a little longer', () async {
      final end = now.add(day * 10);
      final store = TestShop()..isOffline = true;
      final app = await makeApp(saved: subscribedUntil(end), store: store);
      expect(app.access.level, AccessLevel.premium);
      expect(app.access.timeLeft, day * 10);
      await pass(app, day * 10);
      expect((app.access.isOpen, app.access.isLate), (true, true));
      expect(app.access.timeLeft, renewalGrace);
      await pass(app, renewalGrace);
      expect((app.access.isOpen, app.access.timeLeft), (false, null));

      // Apple answers again: it had been renewed all the time.
      store.isOffline = false;
      store.record = Subscription(endsAt: now.add(day * 17));
      await pass(app, Duration.zero);
      expect(app.access.level, AccessLevel.premium);
      expect(app.access.isLate, isFalse);
    });

    test('ends on time without internet once it is cancelled', () async {
      final app = await makeApp(
        saved: subscribedUntil(now.add(day), isTrial: true, willRenew: false),
        store: TestShop()..isOffline = true,
      );
      expect(app.access.level, AccessLevel.trial);
      await pass(app, day);
      expect(app.access.level, AccessLevel.free);
    });

    test('stays for the next start of the app', () async {
      final first = await makeApp();
      await first.access.buy();
      final prefs = await SharedPreferences.getInstance();
      final again = Access(prefs, TestShop(), clock: () => now);
      expect(again.level, AccessLevel.trial);
      expect(again.endsAt, first.access.endsAt);
      expect(again.since, now);
    });

    test('closes at once after a refund', () async {
      final app = await makeApp();
      await app.access.buy();
      await app.shop.refund();
      expect(app.access.level, AccessLevel.free);
      expect(app.widgets.published.last.dailyOnly, isTrue);
      // Also at the next start without internet.
      final prefs = await SharedPreferences.getInstance();
      expect(Access(prefs, TestShop(), clock: () => now).isOpen, isFalse);
      // It can be bought again.
      now = now.add(const Duration(hours: 1));
      await app.access.buy();
      expect(app.access.isOpen, isTrue);
    });

    test('waits for an approval', () async {
      final app = await makeApp(
        store: TestShop()..outcome = BuyOutcome.pending,
      );
      expect(await app.access.buy(), BuyOutcome.pending);
      expect(app.access.isOpen, isFalse);
      await app.shop.change(Subscription(endsAt: now.add(day * 7)));
      expect(app.access.isOpen, isTrue);
    });

    test('changes nothing when the purchase is cancelled or fails', () async {
      final app = await makeApp(
        store: TestShop()..outcome = BuyOutcome.cancelled,
      );
      expect(await app.access.buy(), BuyOutcome.cancelled);
      expect(app.access.isOpen, isFalse);
      app.shop.failure = const ShopException('no');
      await expectLater(app.access.buy(), throwsA(isA<ShopException>()));
      expect(app.access.isOpen, isFalse);
    });

    test('comes back after a new installation, by itself or by hand', () async {
      final store = TestShop()
        ..isOffline = true
        ..record = Subscription(
          endsAt: now.add(day * 3),
          since: now.subtract(day * 28),
        );
      final app = await makeApp(store: store);
      expect(app.access.isOpen, isFalse);
      store.isOffline = false;
      await app.access.restore();
      expect(store.syncs, 1);
      expect(app.access.level, AccessLevel.premium);
      // The free verses count from the first subscription.
      expect(app.state.freeCount, 38);

      final other = await makeApp(store: TestShop()..record = store.record);
      await pumpEventQueue();
      expect(other.access.isOpen, isTrue);
      final none = await makeApp();
      expect(await none.access.restore(), isTrue);
      expect(none.access.isOpen, isFalse);
    });

    test('follows a payment that fails', () async {
      final app = await makeApp(saved: subscribedUntil(now));
      final grace = now.add(day * 16);
      await app.shop.change(
        Subscription(endsAt: now, needsPayment: true, graceEndsAt: grace),
      );
      expect((app.access.isOpen, app.access.closesAt), (true, grace));
      expect(app.widgets.published.last.openUntil, grace);
      await app.shop.change(
        Subscription(endsAt: now, needsPayment: true, isOver: true),
      );
      expect((app.access.isOpen, app.access.needsPayment), (false, true));
      await app.shop.change(Subscription(endsAt: now.add(day * 30)));
      expect((app.access.isOpen, app.access.needsPayment), (true, false));
    });

    test('is not closed by an older record', () async {
      final app = await makeApp();
      await app.access.buy();
      await app.shop.change(Subscription(endsAt: now, isOver: true));
      expect(app.access.isOpen, isTrue);
    });

    test('forgets what earlier versions kept', () async {
      final app = await makeApp(
        saved: {'unlocked': true, 'trial_started_at': 1},
      );
      expect(app.access.level, AccessLevel.free);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('unlocked'), isFalse);
      expect(prefs.containsKey('trial_started_at'), isFalse);
    });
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
                expect(
                  ids[i],
                  isNot(ids[i - 1]),
                  reason: '${p.id} $topic ${ids.length}',
                );
              }
            }
          }
        }

        final start = now;
        for (final day in [0, 1, 2, 20, 290, 300]) {
          now = start.add(Duration(days: day));
          await check();
        }
        await app.access.buy();
        await check();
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

/// `VersePicker` in VerseWidget.swift, line by line, for a widget with the
/// settings it starts with.
class _WidgetRule {
  _WidgetRule(this.shared, this.verses);
  final WidgetSnapshot? shared;
  final List<dynamic> verses;

  ({String id, int position}) entry(DateTime date) {
    final until = shared == null || shared!.dailyOnly
        ? DateTime(0)
        : shared!.openUntil ?? DateTime(9999);
    final day = dayNumber(date);
    final minutes = shared?.interval ?? usualInterval;
    final turns = (day * wholeDay + date.hour * 60 + date.minute) ~/ minutes;
    if (date.isBefore(until)) {
      final position = turnIndex(turns, verses.length);
      return (id: verses[position]['id'] as String, position: position);
    }
    final verse = freeVerse(turns, day, daily: minutes == wholeDay);
    return (id: verse['id'] as String, position: verse['free'] as int);
  }

  int turnIndex(int turn, int length) => (turn * 37) % length;

  Map<String, dynamic> freeVerse(int turn, int day, {required bool daily}) {
    final days = max(0, day - (shared?.firstDay ?? day));
    final opened = max(shared?.freeCount ?? freeAtStart, freeAtStart + days);
    if (opened > verses.length) {
      return verses[turnIndex(turn, verses.length)] as Map<String, dynamic>;
    }
    final rank = !daily
        ? turn % opened
        : opened == freeAtStart
        ? 0
        : opened - 1;
    return verses.firstWhere((v) => v['free'] == rank) as Map<String, dynamic>;
  }
}

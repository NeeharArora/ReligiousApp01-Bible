import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/data/bible.dart';
import 'package:verse_app/src/data/books.dart';
import 'package:verse_app/src/data/content.dart';
import 'package:verse_app/src/services/access.dart';
import 'package:verse_app/src/services/bible_store.dart';
import 'package:verse_app/src/services/shop.dart';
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
    final app = await makeApp(saved: {'trial_started_at': startedToday});
    for (final id in ['web', 'bsb']) {
      await app.state.setBible(bibleInfo(id));
      expect(
        [for (final w in widget) w[id]],
        [for (final v in verses) app.state.textOf(v).text],
      );
    }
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

  group('trial and payment', () {
    test('today is open first, the trial opens all, then it locks', () async {
      final app = await makeApp();
      expect(app.state.access.level, AccessLevel.notStarted);
      expect(app.state.deck, [app.state.dailyVerse]);
      expect(app.widgets.published.last.dailyOnly, isTrue);

      await app.shop.buy(ShopProduct.trial);
      expect(app.state.deck, hasLength(300));
      expect(app.state.access.trialDaysLeft, 7);
      expect(app.widgets.published.last.dailyOnly, isFalse);
      expect(
        app.widgets.published.last.openUntil,
        app.state.access.trialEndsAt,
      );

      now = now.add(const Duration(days: 6, hours: 23));
      expect(app.state.access.isOpen, isTrue);
      expect(app.state.access.trialDaysLeft, 1);

      now = now.add(const Duration(hours: 1));
      expect(app.state.access.level, AccessLevel.ended);
      expect(app.state.access.isOpen, isFalse);
    });

    test('installing the app again does not give another 7 days', () async {
      final keychain = FakeTrialMemory();
      final first = await makeApp(memory: keychain);
      await first.shop.buy(ShopProduct.trial);
      final end = first.state.access.trialEndsAt;
      now = now.add(const Duration(days: 8));
      final second = await makeApp(memory: keychain);
      expect(second.state.access.level, AccessLevel.ended);
      await second.shop.buy(ShopProduct.trial);
      expect(second.state.access.trialEndsAt, end);
      expect(second.state.access.level, AccessLevel.ended);
    });

    test('a refund locks the app again', () async {
      final app = await makeApp();
      await app.shop.buy(ShopProduct.trial);
      await app.shop.buy(ShopProduct.unlock);
      now = now.add(const Duration(days: 30));
      await app.shop.refund(ShopProduct.unlock);
      expect(app.state.access.level, AccessLevel.ended);
      expect(app.widgets.published.last.openUntil, isNotNull);
    });

    test('Apple records are read as bought, refunded or unknown', () {
      const bought = '{"productId":"full_unlock"}';
      const refunded = '{"productId":"full_unlock","revocationDate":1}';
      expect(standingOf([]), Standing.unknown);
      expect(standingOf([refunded]), Standing.refunded);
      expect(standingOf([refunded, bought]), Standing.owned);
      expect(isRevoked(null), isFalse);
      expect(isRevoked(''), isFalse);
    });

    test('paying unlocks for good and tells the widget', () async {
      final app = await makeApp();
      await app.shop.buy(ShopProduct.unlock);
      now = now.add(const Duration(days: 4000));
      expect(app.state.access.level, AccessLevel.unlocked);
      expect(app.widgets.published.last.openUntil, isNull);
      expect(app.widgets.published.last.dailyOnly, isFalse);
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
        final app = await makeApp(saved: {'trial_started_at': startedToday});
        for (final p in cardPalettes) {
          await app.state.setColor(p.id);
          for (final topic in [allTopics, ...topics.keys]) {
            await app.state.setTopic(topic);
            final ids = [
              for (final v in app.state.deck) app.state.lookOf(v).theme.id,
            ];
            for (var i = 1; i < ids.length; i++) {
              expect(ids[i], isNot(ids[i - 1]), reason: '${p.id} $topic');
            }
          }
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

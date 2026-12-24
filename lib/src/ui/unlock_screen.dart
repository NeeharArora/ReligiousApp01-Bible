import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../services/access.dart';
import '../services/price_loader.dart';
import '../services/shop.dart';
import 'card_theme.dart';
import 'help_screen.dart';
import 'modules.dart';
import 'settings_screen.dart';

const _quiet = Color(0xFFEBE4F5);

/// The offer as a full-screen page, shown after the last free verse. [topic] is
/// the id of the topic it ends, or null after all free verses.
class OfferPage extends StatelessWidget {
  const OfferPage({super.key, this.topic});
  final String? topic;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final name = topics[topic]?.toLowerCase();
    final all = state.verses.where((v) => name == null || v.topic == topic);
    final isAll = all.every(state.canOpen);
    return _Offer(
      headline: switch ((name, isAll)) {
        (null, false) => 'You’ve read your ${state.freeCount} free verses',
        (null, true) => 'You’ve read all ${all.length} verses',
        (final name, false) => 'More on $name is in the full app',
        (final name, true) => 'You’ve read every verse on $name',
      },
    );
  }
}

/// The same offer with a way back. [headline] can say what a person was about
/// to open.
class UnlockScreen extends StatelessWidget {
  const UnlockScreen({super.key, this.headline});
  final String? headline;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _theme.bottom,
    appBar: AppBar(
      toolbarHeight: 48,
      backgroundColor: _theme.top,
      foregroundColor: _theme.ink,
    ),
    body: _Offer(headline: headline, hasLinks: true),
  );
}

final _theme = verseCardTheme('purple');

/// The body of both. App Store rule 3.1.1 asks that people see the trial's
/// length, what closes afterwards and the price before the trial starts.
class _Offer extends StatefulWidget {
  const _Offer({this.headline, this.hasLinks = false});

  /// Replaces the headline, unless the trial or the purchase says more.
  final String? headline;
  final bool hasLinks;

  @override
  State<_Offer> createState() => _OfferState();
}

class _OfferState extends State<_Offer> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final access = AppScope.of(context).access;
      if (access.level != AccessLevel.unlocked) access.prices.load();
    });
  }

  /// Runs something in Apple's store. [done] says how it went.
  Future<void> _run(
    Future<void> Function() action, {
    String Function()? done,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) {
      // Gone when the trial or the purchase has just opened everything.
      if (!messenger.mounted) return;
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    // Also reports what arrives after Apple's own window has closed.
    AppScope.of(context).access.shop.onProblem = say;
    setState(() => _busy = true);
    try {
      await action();
      if (done != null) say(done());
    } on ShopException catch (e) {
      say(e.message);
    } on Exception {
      say('The App Store could not finish. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final access = AppScope.of(context).access;
    return DefaultTextStyle.merge(
      style: const TextStyle(
        color: _quiet,
        fontSize: 16.5,
        height: 1.5,
        letterSpacing: -.1,
      ),
      child: _FullPage(
        child: ListenableBuilder(
          listenable: access.prices,
          builder: (context, _) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                // Large text grows this less, so that the offer stays in sight.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.7,
                  child: _Balanced(
                    _headline(access),
                    style: TextStyle(
                      fontSize: 32,
                      height: 1.1,
                      letterSpacing: -.64,
                      fontWeight: FontWeight.w700,
                      color: _theme.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final words in _story(access))
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(words),
                ),
              if (access.level != AccessLevel.unlocked) ..._store(access),
              if (widget.hasLinks) _links(context),
              if (access.shop.isSimulated)
                const Text(
                  'Test version: no real purchase is made.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _headline(Access access) {
    final days = access.trialDaysLeft;
    return switch (access.level) {
      AccessLevel.unlocked => 'Everything is open',
      AccessLevel.trial =>
        days == 1 ? '1 free day left' : '$days free days left',
      AccessLevel.ended => widget.headline ?? 'Your 7 free days are over',
      AccessLevel.notStarted => widget.headline ?? 'Open the full app',
    };
  }

  List<String> _story(Access access) {
    final state = AppScope.of(context);
    final count = state.verses.length;
    final isAll = state.freeCount == count;
    final free = isAll
        ? 'All $count verses stay free.'
        : 'A new free verse opens tomorrow, and another every day after that.';
    final full = isAll
        ? 'The full app adds both complete Bibles, the widget options and the '
              'wallpapers.'
        : 'The full app has all $count verses with explanations, both complete '
              'Bibles, every topic, the widget options and the wallpapers.';
    final offer = access.prices.offer;
    return switch (access.level) {
      AccessLevel.unlocked => [
        'Thank you. The full app is yours, and there is nothing more to pay.',
      ],
      AccessLevel.trial => [
        'The full app is open until your trial ends. After that you keep your '
            'free verses, and the rest closes unless you buy the app once.',
        'Nothing is charged automatically.',
      ],
      AccessLevel.ended => [
        widget.headline == null && !isAll
            ? 'Your ${state.freeCount} free verses stay open, and a new one '
                  'opens every day.'
            : free,
        full,
      ],
      AccessLevel.notStarted => [
        free,
        full,
        if (offer == null || offer.isComplete)
          'The trial is free for 7 days. Then everything beyond your free '
              'verses closes, unless you '
              '${offer == null ? 'buy the app' : 'pay ${offer.price}'} once. '
              'It is not a subscription, and nothing is charged automatically.',
      ],
    };
  }

  List<Widget> _store(Access access) {
    final offer = access.prices.offer;
    final price = offer?.price;
    final canTry =
        access.level == AccessLevel.notStarted && offer?.hasTrial != false;
    VoidCallback? buy(ShopProduct product) => _busy || price == null
        ? null
        : () => _run(() => access.shop.buy(product));
    return [
      if (offer?.problem case final problem?)
        _Problem(problem: problem, offer: offer!, prices: access.prices)
      else ...[
        if (canTry)
          _Choice(
            label: 'Start the 7-day Trial',
            detail: 'Free, and it ends by itself',
            isMain: true,
            onPressed: buy(ShopProduct.trial),
          ),
        _Choice(
          label: price == null ? 'Buy once' : 'Buy once for $price',
          detail: price == null
              ? 'Getting the price…'
              : 'Yours for good, no subscription',
          isMain: !canTry,
          onPressed: buy(ShopProduct.unlock),
        ),
      ],
      _Link(
        label: 'Restore purchase',
        onPressed: _busy
            ? null
            : () => _run(
                access.shop.restore,
                done: () => access.level == AccessLevel.unlocked
                    ? 'Your purchase is back. Everything is open.'
                    : 'No purchase of the full app was found for your Apple '
                          'Account.',
              ),
      ),
    ];
  }

  Widget _links(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      _Link(
        label: 'Privacy',
        isSmall: true,
        onPressed: () => openScreen(context, const PrivacyScreen()),
      ),
      if (HelpScreen.isReady)
        _Link(
          label: 'Help and contact',
          isSmall: true,
          onPressed: () => openScreen(context, const HelpScreen()),
        ),
    ],
  );
}

/// Text with rows of similar length, so that no word stands alone at the end.
class _Balanced extends StatelessWidget {
  const _Balanced(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: box.maxWidth);
      final height = painter.height;
      var width = box.maxWidth;
      while (width > box.maxWidth / 2) {
        painter.layout(maxWidth: width - 8);
        if (painter.height > height) break;
        width -= 8;
      }
      painter.dispose();
      return Align(
        alignment: Alignment.centerLeft,
        heightFactor: 1,
        child: SizedBox(
          width: width,
          child: Text(text, style: style),
        ),
      );
    },
  );
}

/// One of the two ways into the full app, with what sets it apart below it.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.detail,
    required this.isMain,
    required this.onPressed,
  });
  final String label;
  final String detail;
  final bool isMain;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: FilledButton(
      style: _buttonStyle(isMain: isMain),
      onPressed: onPressed,
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    ),
  );
}

ButtonStyle _buttonStyle({required bool isMain}) => FilledButton.styleFrom(
  minimumSize: const Size(64, 58),
  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(29)),
  backgroundColor: isMain ? _theme.ink : const Color(0x26FFFFFF),
  foregroundColor: isMain ? const Color(0xFF1D1D1F) : _theme.ink,
  // Waiting for the price looks calm, not broken.
  disabledBackgroundColor: isMain
      ? const Color(0x4DFFFFFF)
      : const Color(0x1AFFFFFF),
  disabledForegroundColor: _quiet,
);

class _Link extends StatelessWidget {
  const _Link({
    required this.label,
    required this.onPressed,
    this.isSmall = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool isSmall;

  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    heightFactor: 1,
    child: TextButton(
      style: TextButton.styleFrom(
        foregroundColor: isSmall ? _quiet : _theme.ink,
        disabledForegroundColor: _quiet,
        minimumSize: const Size(64, 44),
        textStyle: TextStyle(
          fontFamily: DefaultTextStyle.of(context).style.fontFamily,
          fontSize: isSmall ? 13.5 : 15,
          fontWeight: isSmall ? FontWeight.w400 : FontWeight.w600,
        ),
      ),
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}

/// Takes the place of the buttons while the full app can't be bought.
class _Problem extends StatelessWidget {
  const _Problem({
    required this.problem,
    required this.offer,
    required this.prices,
  });
  final OfferProblem problem;
  final Offer offer;
  final PriceLoader prices;

  @override
  Widget build(BuildContext context) {
    final (title, advice) = switch (problem) {
      OfferProblem.noAnswer => (
        'The App Store did not answer',
        'Check your internet connection and try again.',
      ),
      OfferProblem.notOffered => (
        'The full app is not on sale yet',
        'The App Store does not offer it right now. Please look again later.',
      ),
      OfferProblem.notAllowed => (
        'Purchases are off on this iPhone',
        'You can allow them in the iPhone Settings, under Screen Time.',
      ),
    };
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0x1AFFFFFF),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: _theme.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$advice Your free verses stay open.',
            style: const TextStyle(fontSize: 15, height: 1.4),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: _buttonStyle(isMain: true),
            onPressed: prices.isRetrying ? null : prices.retry,
            child: Text(prices.isRetrying ? 'Asking…' : 'Try again'),
          ),
          if (offer.detail case final detail?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                detail,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, height: 1.35),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fills the space with the violet page, and scrolls only if [child] doesn't
/// fit. A swipe beyond the edge then moves the page view around it.
class _FullPage extends StatefulWidget {
  const _FullPage({required this.child});
  final Widget child;

  @override
  State<_FullPage> createState() => _FullPageState();
}

class _FullPageState extends State<_FullPage> {
  Drag? _outside;

  bool _handOn(BuildContext context, ScrollNotification scroll) {
    if (scroll is OverscrollNotification && scroll.dragDetails != null) {
      final drag = scroll.dragDetails!;
      final around = Scrollable.maybeOf(context, axis: Axis.vertical);
      _outside ??= around?.position.drag(
        DragStartDetails(globalPosition: drag.globalPosition),
        () => _outside = null,
      );
      _outside?.update(drag);
    } else if (scroll is ScrollEndNotification) {
      _outside?.end(scroll.dragDetails ?? DragEndDetails(primaryVelocity: 0));
      _outside = null;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(gradient: _theme.gradient),
    child: SafeArea(
      top: false,
      bottom: false,
      child: LayoutBuilder(
        builder: (_, box) => NotificationListener<ScrollNotification>(
          onNotification: (scroll) => _handOn(context, scroll),
          child: SingleChildScrollView(
            primary: false,
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: box.maxHeight,
                minWidth: box.maxWidth,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  20,
                  24,
                  // Scrolls on under the home indicator.
                  max(20, MediaQuery.paddingOf(context).bottom),
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

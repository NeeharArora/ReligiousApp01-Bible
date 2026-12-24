import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../contact.dart';
import '../data/content.dart';
import '../services/access.dart';
import '../services/price_loader.dart';
import '../services/shop.dart';
import 'card_theme.dart';
import 'modules.dart';
import 'settings_screen.dart';

/// The name of the subscription, as in App Store Connect.
const premiumName = 'Daily Bible 4u Premium';

/// Apple's standard terms, which this app uses.
const termsUrl =
    'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';

/// Apple's own page, for when its sheet can't be opened.
const _subscriptionsUrl = 'https://apps.apple.com/account/subscriptions';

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
        (final name, false) => 'More on $name is part of Premium',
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
    body: _Offer(headline: headline),
  );
}

/// The way to [UnlockScreen] from the menu and the settings.
class PremiumTile extends StatelessWidget {
  const PremiumTile({super.key});

  @override
  Widget build(BuildContext context) {
    final access = AppScope.of(context).access;
    return LinkTile(
      icon: Icons.workspace_premium_rounded,
      label: 'Premium',
      detail: switch (access.level) {
        AccessLevel.free => 'All verses, both Bibles and more',
        AccessLevel.trial when !access.isLate =>
          'Free until ${dayText(access.endsAt!, withYear: false)}',
        _ => 'Manage subscription',
      },
      onTap: () => openScreen(context, const UnlockScreen()),
    );
  }
}

/// "January 25, 2027" in the United States, "25 January 2027" elsewhere.
String dayText(DateTime date, {bool withYear = true}) {
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];
  final month = months[date.month - 1];
  final country = WidgetsBinding.instance.platformDispatcher.locale.countryCode;
  final monthFirst = country == null || country == 'US';
  final day = monthFirst ? '$month ${date.day}' : '${date.day} $month';
  if (!withYear) return day;
  return monthFirst ? '$day, ${date.year}' : '$day ${date.year}';
}

final _theme = verseCardTheme('purple');

/// The body of both. App Store rule 3.1.2 asks for the name, what is included,
/// the price for each period as the clearest of all amounts, what follows the
/// free trial, how to cancel, and links to the terms and the privacy policy.
class _Offer extends StatefulWidget {
  const _Offer({this.headline});

  /// Replaces the headline while Premium is not open.
  final String? headline;

  @override
  State<_Offer> createState() => _OfferState();
}

class _OfferState extends State<_Offer> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).access.prices.load();
    });
  }

  /// Runs something in Apple's store. Its result is a message, if any.
  Future<void> _run(Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } on ShopException catch (e) {
      message = e.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // The page is gone when Premium has just opened everything.
    if (message == null || !messenger.mounted) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _buy(Access access) async => switch (await access.buy()) {
    BuyOutcome.pending =>
      'This needs approval first. Premium opens as soon as it is given.',
    BuyOutcome.bought || BuyOutcome.cancelled => null,
  };

  Future<String?> _restore(Access access) async {
    if (!await access.restore()) return null;
    return access.isOpen
        ? 'Your subscription is active. Everything is open.'
        : 'No active subscription was found for your Apple Account.';
  }

  Future<String?> _manage(Access access) async {
    try {
      await access.manage();
    } on ShopException {
      if (mounted) await openAddress(context, _subscriptionsUrl);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final access = AppScope.of(context).access;
    return DefaultTextStyle.merge(
      style: const TextStyle(
        color: _quiet,
        fontSize: 16,
        height: 1.45,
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
                child: _Large(_headline(access), size: 30),
              ),
              const SizedBox(height: 10),
              Text(_story(access)),
              const SizedBox(height: 18),
              // While Apple keeps trying to take the payment, the way back is
              // the payment method and not a new subscription.
              if (access.isOpen || access.needsPayment)
                _Button(
                  label: 'Manage subscription',
                  onPressed: _busy ? null : () => _run(() => _manage(access)),
                )
              else
                ..._store(access),
              const SizedBox(height: 6),
              _links(access),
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

  String _headline(Access access) => switch (access.level) {
    AccessLevel.trial => 'Your free trial is on',
    AccessLevel.premium => 'You have Premium',
    AccessLevel.free when access.needsPayment =>
      'Your payment didn’t go through',
    AccessLevel.free =>
      widget.headline ?? (access.hasEnded ? 'Premium has ended' : premiumName),
  };

  String _story(Access access) {
    final state = AppScope.of(context);
    final offer = access.prices.offer;
    final price = switch (offer?.price) {
      final price? => '$price ${offer!.period.perPeriod}',
      null => 'the monthly price',
    };
    if (access.needsPayment) {
      final payment =
          'Apple could not take the payment. Please check the payment method '
          'of your Apple Account.';
      return access.isOpen
          ? '$payment Everything stays open until '
                '${dayText(access.closesAt!)}.'
          : '$payment Premium opens again once Apple has it. Your free verses '
                'stay open.';
    }
    if (access.isLate) {
      return 'Everything is open. We could not check with the App Store whether '
          'your subscription has renewed. Please connect to the internet by '
          '${dayText(access.closesAt!)}.';
    }
    final date = access.endsAt == null ? '' : dayText(access.endsAt!);
    return switch ((access.level, access.willRenew)) {
      (AccessLevel.trial, true) =>
        'Everything is open and free until $date. Then it costs $price until '
            'you cancel. To pay nothing, cancel at least 24 hours before that '
            'day.',
      (AccessLevel.trial, false) =>
        'Everything is open and free until $date. You have cancelled, so '
            'nothing will be charged. After that you keep your free verses.',
      (AccessLevel.premium, true) =>
        'Everything is open. Your subscription renews on $date for $price.',
      (AccessLevel.premium, false) =>
        'Everything is open until $date. You have cancelled, so nothing more '
            'will be charged. After that you keep your free verses.',
      (AccessLevel.free, _) when state.freeCount == state.verses.length =>
        'All ${state.verses.length} verses stay free.',
      (AccessLevel.free, _) when access.hasEnded && widget.headline == null =>
        'You keep your ${state.freeCount} free verses, and a new one opens '
            'every day.',
      (AccessLevel.free, _) =>
        'A new free verse opens tomorrow, and another every day after that.',
    };
  }

  /// What Premium is, what it costs and the button.
  List<Widget> _store(Access access) {
    final offer = access.prices.offer;
    if (offer?.problem case final problem?) {
      return [_Problem(problem: problem, offer: offer!, prices: access.prices)];
    }
    final price = offer?.price;
    final cost = '$price ${offer?.period.perPeriod}';
    final trial = offer?.trial?.length;
    final often = offer?.period.often;
    return [
      _Included(hasName: _headline(access) != premiumName),
      const SizedBox(height: 18),
      _Large(
        price == null ? 'Getting the price…' : cost,
        size: price == null ? 22 : 34,
      ),
      if (price != null) ...[
        const SizedBox(height: 4),
        Text(
          '${trial == null ? '' : '$trial free, then $cost. '}'
          'Renews $often until you cancel.',
          style: const TextStyle(fontSize: 15, height: 1.4),
        ),
      ],
      const SizedBox(height: 14),
      _Button(
        label: price == null
            ? 'Subscribe'
            : _busy
            ? 'One moment…'
            : 'Subscribe for $cost',
        onPressed: _busy || price == null
            ? null
            : () => _run(() => _buy(access)),
      ),
      const SizedBox(height: 10),
      const Text(
        'Cancel any time in the iPhone Settings, at least 24 hours before it '
        'renews. Payment is through your Apple Account.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, height: 1.4),
      ),
    ];
  }

  Widget _links(Access access) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      _Link(
        label: 'Restore purchases',
        onPressed: _busy ? null : () => _run(() => _restore(access)),
      ),
      _Link(
        label: 'Terms of Use',
        onPressed: () => openAddress(context, termsUrl),
      ),
      _Link(
        label: 'Privacy',
        onPressed: () => openScreen(context, const PrivacyScreen()),
      ),
    ],
  );
}

/// The headline and the price. Large text grows them less than the rest, so
/// that the offer stays in sight.
class _Large extends StatelessWidget {
  const _Large(this.text, {required this.size});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.6,
    child: _Balanced(
      text,
      style: TextStyle(
        fontSize: size,
        height: 1.12,
        letterSpacing: -.02 * size,
        fontWeight: FontWeight.w700,
        color: _theme.ink,
      ),
    ),
  );
}

/// The name of the subscription and what is in it.
class _Included extends StatelessWidget {
  const _Included({required this.hasName});

  /// False where the headline already says the name.
  final bool hasName;

  @override
  Widget build(BuildContext context) {
    final count = AppScope.of(context).verses.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasName)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              premiumName,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _theme.ink,
              ),
            ),
          ),
        for (final item in [
          'All $count verses with explanations',
          'Two complete Bibles, every chapter',
          'Your own topics and pace in the widget',
          'Wallpapers to save to your photos',
        ])
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3, right: 10),
                  child: Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: _theme.accent,
                  ),
                ),
                Expanded(child: Text(item)),
              ],
            ),
          ),
      ],
    );
  }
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

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size(64, 56),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      backgroundColor: _theme.ink,
      foregroundColor: const Color(0xFF1D1D1F),
      // Waiting for the price looks calm, not broken.
      disabledBackgroundColor: const Color(0x4DFFFFFF),
      disabledForegroundColor: _quiet,
    ),
    onPressed: onPressed,
    child: Text(label, textAlign: TextAlign.center),
  );
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: _theme.ink,
      disabledForegroundColor: _quiet,
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: TextStyle(
        fontFamily: DefaultTextStyle.of(context).style.fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
    ),
    onPressed: onPressed,
    child: Text(label, textAlign: TextAlign.center),
  );
}

/// Takes the place of the buttons while Premium can't be bought.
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
        'Premium is not on sale yet',
        'The App Store does not offer it right now. Please look again later.',
      ),
      OfferProblem.notAllowed => (
        'Purchases are off on this iPhone',
        'You can allow them in the iPhone Settings, under Screen Time.',
      ),
    };
    return Container(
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
          _Button(
            label: prices.isRetrying ? 'Asking…' : 'Try again',
            onPressed: prices.isRetrying ? null : prices.retry,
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

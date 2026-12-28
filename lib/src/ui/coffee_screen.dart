import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../contact.dart';
import '../services/coffee.dart';
import '../services/shop.dart';
import 'modules.dart';

/// Apple's own page, for when its sheet can't be opened.
const _subscriptionsUrl = 'https://apps.apple.com/account/subscriptions';

/// The way to [CoffeeScreen] from the menu and the settings. For people whose
/// old subscription still renews, that comes first.
class CoffeeTile extends StatelessWidget {
  const CoffeeTile({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (AppScope.of(context).coffee.subscriptionRenews) ...[
        LinkTile(
          icon: Icons.info_outline_rounded,
          label: 'Everything is free now',
          detail: 'Please cancel your subscription',
          onTap: () =>
              openScreen(context, const CoffeeScreen(isFarewell: true)),
        ),
        const SizedBox(height: 10),
      ],
      LinkTile(
        icon: Icons.coffee_outlined,
        label: 'Buy me a coffee',
        detail: 'Everything stays free without it',
        onTap: () => openScreen(context, const CoffeeScreen()),
      ),
    ],
  );
}

/// The small white button in the bar below each verse.
class CoffeeButton extends StatelessWidget {
  const CoffeeButton({super.key});

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: Semantics(
      button: true,
      label: 'Buy me a coffee',
      child: Material(
        color: Colors.white,
        elevation: 1.5,
        shape: const StadiumBorder(side: BorderSide(color: Color(0x1A000000))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openScreen(context, const CoffeeScreen()),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(13, 6, 16, 6),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.coffee_outlined, size: 23, color: _buttonInk),
                  SizedBox(width: 8),
                  Text(
                    'Buy me\na coffee',
                    style: TextStyle(
                      fontSize: 14,
                      height: 16 / 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.1,
                      color: _buttonInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

const _buttonInk = Color(0xFF1C1C1E);

/// An optional thank-you. App Store rule 3.1.1 allows it as a purchase, and it
/// must not sound like a gift to a church or a charity (3.2.2).
class CoffeeScreen extends StatefulWidget {
  const CoffeeScreen({super.key, this.isFarewell = false});

  /// Whether to help cancel the old subscription instead, while it renews.
  final bool isFarewell;

  @override
  State<CoffeeScreen> createState() => _CoffeeScreenState();
}

class _CoffeeScreenState extends State<CoffeeScreen> {
  bool _busy = false;
  bool _isThanked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).coffee.prices.load();
    });
  }

  /// Runs something in Apple's store. A problem becomes a message.
  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on ShopException catch (e) {
      if (mounted) say(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buy(Coffee coffee) async {
    final outcome = await coffee.shop.buy();
    if (!mounted) return;
    switch (outcome) {
      case BuyOutcome.bought:
        setState(() => _isThanked = true);
      case BuyOutcome.pending:
        say(context, 'Thank you! This needs approval first.');
      case BuyOutcome.cancelled:
    }
  }

  Future<void> _manage(Coffee coffee) async {
    try {
      await coffee.manage();
    } on ShopException {
      if (mounted) await openAddress(context, _subscriptionsUrl);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final coffee = state.coffee;
    return Scaffold(
      appBar: AppBar(toolbarHeight: 48),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                // The eye sees the middle a little higher.
                padding: const EdgeInsets.only(top: 16, bottom: 64),
                child: ListenableBuilder(
                  listenable: coffee.prices,
                  builder: (context, _) => Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_isThanked)
                        ..._thanks(coffee)
                      else if (widget.isFarewell && coffee.subscriptionRenews)
                        ..._farewell(coffee, state.verses.length)
                      else
                        ..._ask(coffee),
                      if (coffee.shop.isSimulated)
                        const _Small('Test version: no real purchase is made.'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _ask(Coffee coffee) => [
    const _Cup(),
    const _Headline('Buy me a coffee'),
    const _Story(
      'Every verse, both Bibles, the widgets and the wallpapers are free. If '
      'the app helps you, you can say thank you with a coffee.',
    ),
    if (coffee.prices.offer?.problem case final problem?)
      ..._problem(problem, coffee)
    else ...[
      FilledButton(
        onPressed: _canBuy(coffee) ? () => _run(() => _buy(coffee)) : null,
        child: Text(switch (coffee.prices.offer?.price) {
          null => 'Getting the price…',
          _ when _busy => 'One moment…',
          final price => 'Buy a coffee for $price',
        }, textAlign: TextAlign.center),
      ),
      const _Small(
        'One payment through your Apple Account. It doesn’t renew and doesn’t '
        'unlock anything.',
      ),
    ],
  ];

  List<Widget> _thanks(Coffee coffee) => [
    const _Cup(),
    const _Headline('Thank you!'),
    const _Story('Your coffee helps keep Daily Bible 4u free for everyone.'),
    FilledButton(
      onPressed: () => Navigator.of(context).pop(),
      child: const Text('Back to the verses', textAlign: TextAlign.center),
    ),
    if (coffee.prices.offer?.price case final price?) ...[
      const SizedBox(height: 10),
      _LightButton(
        label: _busy ? 'One moment…' : 'Buy another for $price',
        onPressed: _canBuy(coffee) ? () => _run(() => _buy(coffee)) : null,
      ),
    ],
  ];

  List<Widget> _farewell(Coffee coffee, int count) => [
    const _Headline('Everything is free now'),
    _Story(
      'You no longer need Premium. All $count verses, both Bibles, the widgets '
      'and the wallpapers are open for everyone.\n\nYour subscription is still '
      'active at Apple. Cancel it so that you aren’t charged again.',
    ),
    FilledButton(
      onPressed: _busy ? null : () => _run(() => _manage(coffee)),
      child: const Text('Manage subscription', textAlign: TextAlign.center),
    ),
  ];

  /// Takes the place of the button while the coffee can't be bought.
  List<Widget> _problem(OfferProblem problem, Coffee coffee) {
    final prices = coffee.prices;
    return [
      Tile(
        child: Text(switch (problem) {
          OfferProblem.noAnswer =>
            'The App Store did not answer. Check your internet connection and '
                'try again.',
          OfferProblem.notOffered =>
            'The App Store does not offer the coffee right now. Please look '
                'again later.',
          OfferProblem.notAllowed =>
            'Purchases are off on this iPhone. You can allow them in the '
                'iPhone Settings, under Screen Time.',
        }, style: Theme.of(context).textTheme.bodyLarge),
      ),
      const SizedBox(height: 10),
      _LightButton(
        label: prices.isRetrying ? 'Asking…' : 'Try again',
        onPressed: prices.isRetrying ? null : prices.retry,
      ),
      if (prices.offer?.detail case final detail?) _Small(detail),
    ];
  }

  bool _canBuy(Coffee coffee) =>
      !_busy && coffee.prices.offer?.isComplete == true;
}

class _Headline extends StatelessWidget {
  const _Headline(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6),
      style: Theme.of(context).textTheme.headlineMedium,
    ),
  );
}

class _Story extends StatelessWidget {
  const _Story(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 24),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyLarge,
    ),
  );
}

class _Small extends StatelessWidget {
  const _Small(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13.5),
    ),
  );
}

class _LightButton extends StatelessWidget {
  const _LightButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: colors.surfaceContainerLow,
        foregroundColor: colors.onSurface,
      ),
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// Our own drawing, in the colors of the verse cards.
class _Cup extends StatelessWidget {
  const _Cup();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Center(
      child: CustomPaint(
        size: const Size.square(150),
        painter: _CupPainter(
          // Violet is hard to see on a black page.
          Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF8461BD)
              : const Color(0xFF553486),
        ),
      ),
    ),
  );
}

class _CupPainter extends CustomPainter {
  const _CupPainter(this.cup);
  final Color cup;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a square of 120 by 120.
    canvas.scale(size.width / 120);
    final fill = Paint()..color = cup;
    Paint line(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    final steam = line(const Color(0xFFC99A3A), 5);
    for (final (x, y, h) in [
      (44.0, 14.0, 21.0),
      (62.0, 10.0, 24.0),
      (80.0, 14.0, 21.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..relativeCubicTo(-7, h * .38, 7, h * .57, 0, h),
        steam,
      );
    }
    canvas
      ..drawArc(
        const Rect.fromLTWH(82, 54, 28, 28),
        -1.8,
        3.6,
        false,
        line(cup, 8),
      )
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          24,
          46,
          94,
          102,
          bottomLeft: const Radius.circular(24),
          bottomRight: const Radius.circular(24),
        ),
        fill,
      )
      ..drawPath(
        Path()
          ..moveTo(59, 88)
          ..relativeCubicTo(-16, -10, -16, -26, -6, -26)
          ..relativeCubicTo(4, 0, 6, 4, 6, 4)
          ..relativeCubicTo(0, 0, 2, -4, 6, -4)
          ..relativeCubicTo(10, 0, 10, 16, -6, 26)
          ..close(),
        Paint()..color = const Color(0xFFF4D680),
      )
      ..drawLine(
        const Offset(16, 110),
        const Offset(102, 110),
        line(const Color(0xFFD9C6A6), 6),
      );
  }

  @override
  bool shouldRepaint(_CupPainter old) => old.cup != cup;
}

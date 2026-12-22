import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/access.dart';
import '../services/shop.dart';
import 'modules.dart';

/// Explains the trial and the one-time fee, and starts either of them.
///
/// App Store rule 3.1.1 asks that people see the trial's length, what stops
/// working afterwards and the price before the trial starts.
class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key, this.onDone});

  /// Used on first launch, where there is no screen to go back to.
  final VoidCallback? onDone;

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  String? _price;
  bool _priceLoaded = false;
  bool _busy = false;
  AppState? _state;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_state == null) {
      _state = AppScope.of(context);
      _loadPrice();
    }
  }

  Future<void> _loadPrice() async {
    String? price;
    try {
      price = await _state!.access.shop.unlockPrice();
    } on Exception {
      price = null;
    }
    if (mounted) {
      setState(() {
        _price = price;
        _priceLoaded = true;
      });
    }
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    } on ShopException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('The App Store could not finish. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _close() {
    final done = widget.onDone;
    done != null ? done() : Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final access = AppScope.of(context).access;
    final shop = access.shop;
    final level = access.level;
    final text = Theme.of(context).textTheme;
    final price = _price;
    final body = text.bodyLarge;
    final locked = level != AccessLevel.unlocked;
    return AppPage(
      showBack: widget.onDone == null,
      title: switch (level) {
        AccessLevel.notStarted => 'Try everything free for 7 days',
        AccessLevel.trial => 'Your trial is running',
        AccessLevel.ended => 'Keep every card open',
        AccessLevel.unlocked => 'Everything is unlocked',
      },
      intro: locked ? null : 'Thank you. There is nothing more to pay.',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (level == AccessLevel.notStarted)
            FilledButton(
              onPressed: _busy || price == null
                  ? null
                  : () => _run(() => shop.buy(ShopProduct.trial)),
              child: const Text('Start the 7-day trial'),
            )
          else if (locked)
            FilledButton(
              onPressed: _busy || price == null
                  ? null
                  : () => _run(() => shop.buy(ShopProduct.unlock)),
              child: Text(
                price == null
                    ? 'Unlock everything'
                    : 'Unlock everything · $price',
              ),
            ),
          TextButton(
            onPressed: _close,
            child: Text(switch (level) {
              AccessLevel.notStarted ||
              AccessLevel.ended => 'Continue with one verse a day',
              _ => 'Go to the cards',
            }),
          ),
        ],
      ),
      children: [
        if (locked) ...[
          const Tile(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                _Point(
                  Icons.style_rounded,
                  'All verse cards, topics and explanations',
                ),
                _Point(
                  Icons.widgets_rounded,
                  'Every widget choice: Bible, topic, color and timing',
                ),
                _Point(
                  Icons.wallpaper_rounded,
                  'Wallpapers to save to your photos',
                ),
                _Point(
                  Icons.palette_rounded,
                  'All four palettes and ten card colors',
                ),
                _Point(Icons.menu_book_rounded, 'More Bibles to download'),
              ],
            ),
          ),
          Tile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  level == AccessLevel.ended
                      ? 'Without the payment, you still get one verse a day in '
                            'the app and on the widget.'
                      : 'After 7 days, everything above locks. You still get '
                            'one verse a day in the app and on the widget.',
                  style: body,
                ),
                const SizedBox(height: 12),
                Text(
                  price != null
                      ? 'To keep everything, pay $price once. It is not a '
                            'subscription, and you are not charged '
                            'automatically.'
                      : _priceLoaded
                      ? 'The price could not be loaded from the App Store. '
                            'Check your connection and try again.'
                      : 'Loading the price…',
                  style: body,
                ),
              ],
            ),
          ),
          if (_priceLoaded && price == null)
            TextButton(onPressed: _loadPrice, child: const Text('Try again')),
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(
                    shop.restore,
                    done: 'Your purchases have been checked.',
                  ),
            child: const Text('Restore purchase'),
          ),
        ],
        if (shop.isSimulated)
          Text(
            'Test version: no real purchase is made.',
            textAlign: TextAlign.center,
            style: text.bodyMedium,
          ),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 14),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    ),
  );
}

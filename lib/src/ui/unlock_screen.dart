import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/access.dart';
import '../services/shop.dart';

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
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: widget.onDone == null),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
          children: [
            Text(switch (level) {
              AccessLevel.notStarted => 'Try everything free for 7 days',
              AccessLevel.trial => 'Your trial is running',
              AccessLevel.ended => 'Keep every card open',
              AccessLevel.unlocked => 'Everything is unlocked',
            }, style: text.headlineMedium),
            const SizedBox(height: 20),
            if (level == AccessLevel.unlocked)
              Text(
                'Thank you. There is nothing more to pay.',
                style: text.bodyLarge,
              )
            else ...[
              const _Point(
                Icons.style_outlined,
                'All verse cards, topics and explanations',
              ),
              const _Point(
                Icons.widgets_outlined,
                'Every widget choice: Bible, topic, color and timing',
              ),
              const _Point(
                Icons.wallpaper_outlined,
                'Wallpapers to save to your photos',
              ),
              const _Point(Icons.palette_outlined, 'All five card colors'),
              const _Point(Icons.menu_book_outlined, 'More Bibles to download'),
              const SizedBox(height: 16),
              Text(
                level == AccessLevel.ended
                    ? 'Without the payment, you still get one verse a day in '
                          'the app and on the widget.'
                    : 'After 7 days, everything above locks. You still get '
                          'one verse a day in the app and on the widget.',
                style: text.bodyLarge,
              ),
              const SizedBox(height: 12),
              Text(
                price != null
                    ? 'To keep everything, pay $price once. It is not a '
                          'subscription, and you are not charged automatically.'
                    : _priceLoaded
                    ? 'The price could not be loaded from the App Store. '
                          'Check your connection and try again.'
                    : 'Loading the price…',
                style: text.bodyLarge,
              ),
              const SizedBox(height: 26),
              if (level == AccessLevel.notStarted)
                FilledButton(
                  onPressed: _busy || price == null
                      ? null
                      : () => _run(() async {
                          await shop.buy(ShopProduct.trial);
                        }),
                  child: const Text('Start the 7-day trial'),
                )
              else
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
              if (_priceLoaded && price == null)
                TextButton(
                  onPressed: _loadPrice,
                  child: const Text('Try again'),
                ),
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
            TextButton(
              onPressed: _close,
              child: Text(switch (level) {
                AccessLevel.notStarted ||
                AccessLevel.ended => 'Continue with one verse a day',
                _ => 'Go to the cards',
              }),
            ),
            if (shop.isSimulated)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Test version: no real purchase is made.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
              ),
          ],
        ),
      ),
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

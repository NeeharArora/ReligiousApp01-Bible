import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/access.dart';
import '../services/shop.dart';
import 'modules.dart';

/// Offers the one-time fee. Once the free days are over this is the only
/// screen, so it has no way back until the app is bought.
class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key});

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

  @override
  Widget build(BuildContext context) {
    final access = AppScope.of(context).access;
    final shop = access.shop;
    final level = access.level;
    final text = Theme.of(context).textTheme;
    final price = _price;
    final body = text.bodyLarge;
    final unpaid = level != AccessLevel.unlocked;
    final days = access.trialDaysLeft;
    return AppPage(
      showBack: access.isOpen,
      title: switch (level) {
        AccessLevel.trial =>
          days == 1 ? '1 free day left' : '$days free days left',
        AccessLevel.ended => 'Your 7 free days are over',
        AccessLevel.unlocked => 'Everything is unlocked',
      },
      intro: switch (level) {
        AccessLevel.trial =>
          'After that, the whole app locks until you buy it.',
        AccessLevel.ended => 'Buy the app once to keep reading.',
        AccessLevel.unlocked => 'Thank you. There is nothing more to pay.',
      },
      footer: unpaid
          ? FilledButton(
              onPressed: _busy || price == null
                  ? null
                  : () => _run(shop.buyUnlock),
              child: Text(price == null ? 'Buy' : 'Buy once for $price'),
            )
          : null,
      children: [
        if (unpaid) ...[
          const Tile(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                _Point(
                  Icons.style_rounded,
                  'All verse cards, topics and explanations',
                ),
                _Point(Icons.widgets_rounded, 'The Home Screen widget'),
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
            child: Text(
              _priceLoaded && price == null
                  ? 'The price could not be loaded from the App Store. Check '
                        'your connection and try again.'
                  : 'You pay one time. It is not a subscription, and you are '
                        'never charged automatically.',
              style: body,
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

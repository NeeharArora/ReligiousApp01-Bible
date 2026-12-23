import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/access.dart';
import '../services/shop.dart';
import 'help_screen.dart';
import 'modules.dart';
import 'settings_screen.dart';

/// Offers the free trial and the one-time fee. App Store rule 3.1.1 asks that
/// people see the trial's length, what locks afterwards and the price before
/// the trial starts. Once the free days are over this is the only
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
      // Reports problems that arrive after Apple's own window has closed.
      _state!.access.shop.onProblem = _say;
      _loadPrice();
    }
  }

  @override
  void dispose() {
    final shop = _state?.access.shop;
    if (shop?.onProblem == _say) shop?.onProblem = null;
    super.dispose();
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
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
      showBack: level != AccessLevel.ended,
      title: switch (level) {
        AccessLevel.notStarted => 'Free for 7 days',
        AccessLevel.trial =>
          days == 1 ? '1 free day left' : '$days free days left',
        AccessLevel.ended => 'Your 7 free days are over',
        AccessLevel.unlocked => 'Everything is unlocked',
      },
      intro: switch (level) {
        AccessLevel.notStarted => 'Everything opens, and nothing is charged.',
        AccessLevel.trial =>
          'After that, the whole app locks until you buy it.',
        AccessLevel.ended => 'Buy the app once to keep reading.',
        AccessLevel.unlocked => 'Thank you. There is nothing more to pay.',
      },
      footer: !unpaid
          ? null
          : level == AccessLevel.notStarted
          ? FilledButton(
              // The price has to be on screen before the trial can start.
              onPressed: _busy || price == null
                  ? null
                  : () => _run(() => shop.buy(ShopProduct.trial)),
              child: const Text('Start the 7-day Trial'),
            )
          : FilledButton(
              onPressed: _busy || price == null
                  ? null
                  : () => _run(() => shop.buy(ShopProduct.unlock)),
              child: Text(price == null ? 'Buy' : 'Buy once for $price'),
            ),
      children: [
        if (unpaid) ...[
          Tile(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                const _Point(
                  Icons.style_rounded,
                  'All verse cards, topics and explanations',
                ),
                const _Point(
                  Icons.menu_book_rounded,
                  'Two complete Bibles, to read without internet',
                ),
                const _Point(Icons.bookmark_rounded, 'Your saved verses'),
                const _Point(Icons.widgets_rounded, 'The Home Screen widget'),
                const _Point(
                  Icons.wallpaper_rounded,
                  'Wallpapers to save to your photos',
                ),
                const _Point(
                  Icons.palette_rounded,
                  'All four palettes and ten card colors',
                ),
                if (AppScope.of(context).bibles.canDownload)
                  const _Point(
                    Icons.download_rounded,
                    'More Bibles to download',
                  ),
              ],
            ),
          ),
          Tile(
            child: Text(
              _priceLoaded && price == null
                  ? 'The price could not be loaded from the App Store. Check '
                        'your connection and try again.'
                  : price != null && level == AccessLevel.notStarted
                  ? 'After 7 days the whole app locks: every verse and '
                        'explanation, both Bibles, your saved verses, the '
                        'wallpapers and the widget. To keep '
                        'it all, you pay $price once. It is not a '
                        'subscription, and you are never charged '
                        'automatically.\n\nApple asks you to confirm the free '
                        '7-day Trial. It costs nothing.'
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
        TextButton(
          onPressed: () => openScreen(context, const PrivacyScreen()),
          child: const Text('Privacy'),
        ),
        if (HelpScreen.isReady)
          TextButton(
            onPressed: () => openScreen(context, const HelpScreen()),
            child: const Text('Help and contact'),
          ),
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

/// The offer as a full-screen page, shown after the last free verse. [topic] is
/// the id of the topic it ends, or null after all free verses.
class OfferPage extends StatelessWidget {
  const OfferPage({super.key, this.topic});
  final String? topic;

  @override
  Widget build(BuildContext context) => Center(
    child: FilledButton(
      onPressed: () => openScreen(context, const UnlockScreen()),
      child: const Text('Start the 7-day Trial'),
    ),
  );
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

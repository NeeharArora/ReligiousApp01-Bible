import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoTimerPicker, CupertinoTimerPickerMode;
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'modules.dart';

/// Such as "Every 5 minutes" or "Every 2 hours 15 minutes".
String intervalName(int minutes) {
  if (minutes == wholeDay) return 'Once a day';
  String count(int n, String unit) => n == 1 ? '1 $unit' : '$n ${unit}s';
  final hours = minutes ~/ 60, rest = minutes % 60;
  if (rest == 0) return hours == 1 ? 'Every hour' : 'Every $hours hours';
  if (hours == 0) return rest == 1 ? 'Every minute' : 'Every $rest minutes';
  return 'Every ${count(hours, 'hour')} ${count(rest, 'minute')}';
}

/// Shows how often the widgets change, and leads to the choice.
class WidgetIntervalTile extends StatelessWidget {
  const WidgetIntervalTile({super.key});

  @override
  Widget build(BuildContext context) => LinkTile(
    icon: Icons.timer_outlined,
    label: 'Widget verse changes',
    detail: intervalName(AppScope.of(context).widgetInterval),
    onTap: () => openScreen(context, const WidgetIntervalScreen()),
  );
}

/// Chooses how long each verse stays in the Home Screen and Lock Screen widgets.
class WidgetIntervalScreen extends StatelessWidget {
  const WidgetIntervalScreen({super.key});

  static const choices = [1, 5, 15, 30, usualInterval, wholeDay];

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final chosen = state.widgetInterval;
    final isOwn = !choices.contains(chosen);

    Widget row(
      String label,
      bool isChosen,
      VoidCallback onTap, {
      String? sub,
    }) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(
        isChosen ? Icons.check_circle_rounded : Icons.circle_outlined,
        color: isChosen ? colors.primary : colors.outline,
      ),
      title: Text(label),
      subtitle: sub == null ? null : Text(sub),
      selected: isChosen,
      onTap: onTap,
    );

    return AppPage(
      title: 'Widget verse changes',
      intro: 'How often the verse changes on your Home Screen and Lock Screen.',
      children: [
        Tile(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Column(
            children: [
              for (final minutes in choices)
                row(
                  intervalName(minutes),
                  minutes == chosen,
                  () => state.setWidgetInterval(minutes),
                ),
              row(
                'Your own time',
                isOwn,
                () async {
                  final minutes = await _askTime(context, chosen);
                  if (minutes != null) await state.setWidgetInterval(minutes);
                },
                sub: isOwn ? intervalName(chosen) : 'Choose hours and minutes',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'iPhone decides the exact moment, so a verse can change a little '
            'late. Apple recommends 5 minutes or more.\n\n'
            'If you chose a time under Edit Widget, that widget keeps it.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  static Future<int?> _askTime(BuildContext context, int current) {
    // The picker ends at 23 hours 59 minutes.
    var minutes = current == wholeDay ? usualInterval : current;
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                Text(
                  minutes == 0 ? 'Choose a time' : intervalName(minutes),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                CupertinoTimerPicker(
                  mode: CupertinoTimerPickerMode.hm,
                  initialTimerDuration: Duration(minutes: minutes),
                  onTimerDurationChanged: (time) =>
                      setState(() => minutes = time.inMinutes),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: minutes == 0
                        ? null
                        : () => Navigator.pop(context, minutes),
                    child: const Text('Use this time'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

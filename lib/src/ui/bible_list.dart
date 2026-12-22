import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/bible.dart';
import '../services/bible_store.dart';

/// Choose a Bible, and download or remove the ones that are not built in.
class BibleList extends StatelessWidget {
  const BibleList({super.key, this.builtInOnly = false});
  final bool builtInOnly;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Column(
      children: [
        for (final info in bibleCatalog)
          if (info.isBuiltIn || !builtInOnly) _tile(context, state, info),
      ],
    );
  }

  Widget _tile(BuildContext context, AppState state, BibleInfo info) {
    final installed = state.bibles.isInstalled(info);
    final chosen = state.bible.id == info.id;
    final progress = state.downloadProgress(info);
    final locked = !info.isBuiltIn && !installed && !state.access.isOpen;
    final megabytes = (info.downloadBytes ?? 0) / 1000000;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(
        chosen ? Icons.check_circle_rounded : Icons.circle_outlined,
        color: chosen
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.outline,
      ),
      title: Text(info.name),
      subtitle: Text(
        info.isBuiltIn || installed
            ? info.description
            : locked
            ? '${info.description}. Opens with the trial.'
            : state.bibles.canDownload
            ? '${info.description}. ${megabytes.toStringAsFixed(1)} MB'
            : '${info.description}. Download coming soon.',
      ),
      enabled: installed,
      selected: chosen,
      onTap: installed ? () => state.setBible(info) : null,
      trailing: info.isBuiltIn
          ? null
          : progress != null
          ? SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                value: progress == 0 ? null : progress,
                strokeWidth: 3,
              ),
            )
          : installed
          ? IconButton(
              tooltip: 'Remove ${info.name}',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => state.removeBible(info),
            )
          : IconButton(
              tooltip: 'Download ${info.name}',
              icon: const Icon(Icons.download_outlined),
              onPressed: locked || !state.bibles.canDownload
                  ? null
                  : () => _download(context, state, info),
            ),
    );
  }

  Future<void> _download(
    BuildContext context,
    AppState state,
    BibleInfo info,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await state.downloadBible(info);
      messenger.showSnackBar(
        SnackBar(content: Text('${info.name} is ready to use offline.')),
      );
    } on DownloadException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('This Bible could not be saved. Please try again.'),
        ),
      );
    }
  }
}

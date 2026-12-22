import 'package:material_ui/material_ui.dart';

import '../contact.dart';
import 'modules.dart';

/// How to reach the people who make the app.
class HelpScreen extends StatelessWidget {
  const HelpScreen({
    super.key,
    this.email = supportEmail,
    this.website = websiteUrl,
  });

  final String email;
  final String website;

  static bool get isReady => supportEmail != '' && websiteUrl != '';

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Help and contact',
    children: [
      LinkTile(
        icon: Icons.mail_rounded,
        label: 'Write to us',
        detail: email,
        onTap: () => openAddress(context, email),
      ),
      LinkTile(
        icon: Icons.help_rounded,
        label: 'Common questions',
        detail: 'Opens our support page',
        onTap: () => openAddress(context, website),
      ),
      LinkTile(
        icon: Icons.privacy_tip_rounded,
        label: 'Privacy policy',
        detail: 'Opens our website',
        onTap: () => openAddress(context, '${website}privacy.html'),
      ),
    ],
  );
}

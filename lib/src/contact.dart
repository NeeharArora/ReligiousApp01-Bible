import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// The public address that answers people, and the folder with the pages from
/// tool/build_site.py, ending in "/". The app shows its contact rows once both
/// are filled in, and an App Store upload is refused without them (rules 1.5
/// and 5.1.1).
const supportEmail = 'religion4u.bible@gmail.com';
const websiteUrl = 'https://neehararora.github.io/daily-bible-4u/';

/// Opens a page or an email. If the phone can't, the address is copied.
Future<void> openAddress(BuildContext context, String address) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = address.contains('@')
      ? Uri(scheme: 'mailto', path: address)
      : Uri.parse(address);
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on PlatformException {
    opened = false;
  }
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: address));
  messenger.showSnackBar(SnackBar(content: Text('Copied: $address')));
}

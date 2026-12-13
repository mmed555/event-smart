import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n.dart';
import 'material.dart';

/// Opens a link, an e-mail address or a phone number in the right app. When
/// the phone cannot (no mail app, no handler) the text is copied instead and
/// the user is told.
Future<void> openLink(BuildContext context, String target) async {
  final s = context.s;
  final messenger = ScaffoldMessenger.of(context);
  final uri = linkUri(target);
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: target));
  messenger.showSnackBar(SnackBar(content: Text(s.t('linkCopied'))));
}

/// `a@b.eg` -> mailto:, `+20 100 …` -> tel:, anything else as given (https:// added when missing).
Uri linkUri(String target) {
  final t = target.trim();
  if (RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(t)) return Uri(scheme: 'mailto', path: t);
  if (RegExp(r'^\+?[\d\s()-]{5,}$').hasMatch(t)) return Uri(scheme: 'tel', path: t.replaceAll(RegExp(r'[\s()-]'), ''));
  return Uri.parse(t.contains('://') ? t : 'https://$t');
}

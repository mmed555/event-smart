import 'package:share_plus/share_plus.dart';

import 'l10n.dart';
import 'material.dart';

/// Opens Android's share sheet with [text]. [subject] is used by mail apps.
/// The share position is given on tablets (the sheet anchors to it).
Future<void> shareText(BuildContext context, String text, {String? subject}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject, sharePositionOrigin: origin));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('couldNotShare'))));
    }
  }
}

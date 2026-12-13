import '../core/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'common.dart';

class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.icon, required this.label, required this.value, this.onTap, this.color});
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  /// Defaults to the theme's primary.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colors.primary;
    return AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(height: 10),
          Text(label, style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
          Text(value, style: AppTheme.mono(size: 17)),
        ]),
      );
  }
}

/// A 2-column grid of [KpiTile]s.
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final w = (c.maxWidth - 10) / 2;
          return Wrap(spacing: 10, runSpacing: 10, children: [for (final k in children) SizedBox(width: w, child: k)]);
        },
      );
}

/// Bottom sheet for rejecting something (an event, a vendor's KYC, a service
/// order). Returns "Reason — message", or null when cancelled. The message is
/// required so the other side always knows why.
Future<String?> showRejectSheet(
  BuildContext context, {
  required String title,
  required List<String> reasonKeys,
  String bodyKey = 'rejectBody',
  String confirmKey = 'sendRejection',
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RejectSheet(title: title, reasonKeys: reasonKeys, bodyKey: bodyKey, confirmKey: confirmKey),
  );
}

class _RejectSheet extends StatefulWidget {
  const _RejectSheet({required this.title, required this.reasonKeys, required this.bodyKey, required this.confirmKey});
  final String title;
  final List<String> reasonKeys;
  final String bodyKey;
  final String confirmKey;

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  late String _reason = widget.reasonKeys.first;
  final _message = TextEditingController();
  bool _showError = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _send() {
    if (_message.text.trim().isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.pop(context, '${context.tr(_reason)} — ${_message.text.trim()}');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(s.t(widget.bodyKey), style: TextStyle(color: context.colors.body)),
          const SizedBox(height: 14),
          Text(s.t('mainReason'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 6),
          RadioGroup<String>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v ?? _reason),
            child: Column(children: [
              for (final key in widget.reasonKeys)
                RadioListTile<String>(
                  value: key,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: context.colors.danger,
                  title: Text(s.t(key)),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _message,
            minLines: 3,
            maxLines: 5,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: s.t('messageRequired'),
              errorText: _showError ? s.t('required') : null,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(s.t('cancel')))),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: context.colors.dangerFill),
                onPressed: _send,
                child: Text(s.t(widget.confirmKey)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Approve / reject buttons pinned to the bottom of a review screen.
class DecisionBar extends StatelessWidget {
  const DecisionBar({
    super.key,
    required this.onApprove,
    required this.onReject,
    required this.approveLabel,
    this.busy = false,
    this.onRevise,
    this.reviseLabel,
  });
  final VoidCallback? onApprove;
  final VoidCallback onReject;
  final String approveLabel;
  final bool busy;

  /// A third decision between the two (the KYC "Request revision").
  final VoidCallback? onRevise;
  final String? reviseLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reject = OutlinedButton(
      key: const ValueKey('decision-reject'),
      onPressed: busy ? null : onReject,
      style: OutlinedButton.styleFrom(foregroundColor: c.danger, side: BorderSide(color: c.danger.withValues(alpha: 0.5))),
      child: Text(context.tr('reject')),
    );
    final approve = FilledButton(
      key: const ValueKey('decision-approve'),
      style: FilledButton.styleFrom(backgroundColor: c.successFill),
      onPressed: busy ? null : onApprove,
      child: busy ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.onPrimary)) : Text(approveLabel),
    );
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.border))),
        child: onRevise == null
            ? Row(children: [Expanded(child: reject), const SizedBox(width: 10), Expanded(child: approve)])
            : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: reject),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('decision-revise'),
                      onPressed: busy ? null : onRevise,
                      child: Text(reviseLabel ?? '', textAlign: TextAlign.center),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                approve,
              ]),
      ),
    );
  }
}

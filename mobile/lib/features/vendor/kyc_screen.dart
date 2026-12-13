import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'vendor_home_screen.dart';

/// Upload Commercial Register + Tax Card, then submit for review.
/// Upload -> Review (Super Admin) -> Verified.
class KycScreen extends ConsumerWidget {
  const KycScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(vendorKycProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('kycTitle')),
        actions: [
          if (async.valueOrNull != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: Center(child: _statusChip(context, async.valueOrNull!.status)),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(vendorKycProvider)),
        data: (kyc) => RefreshIndicator(
          onRefresh: () => ref.refresh(vendorKycProvider.future),
          child: ListView(padding: const EdgeInsets.all(18), children: [KycForm(kyc: kyc)]),
        ),
      ),
    );
  }
}

/// The verification steps, the two document slots with their numbers and the
/// submit button. Used by the KYC screen and by the onboarding gate (the
/// website's gate carries the same form).
class KycForm extends ConsumerStatefulWidget {
  const KycForm({super.key, required this.kyc});
  final VendorKyc kyc;

  @override
  ConsumerState<KycForm> createState() => _KycFormState();
}

class _KycFormState extends ConsumerState<KycForm> {
  static const _maxBytes = 5 * 1024 * 1024;
  KycDocType? _uploading;
  bool _submitting = false;
  late final _crNumber = TextEditingController(text: widget.kyc.documents[KycDocType.commercialRegister]?.docNumber ?? '');
  late final _taxNumber = TextEditingController(text: widget.kyc.documents[KycDocType.taxCard]?.docNumber ?? '');

  @override
  void dispose() {
    _crNumber.dispose();
    _taxNumber.dispose();
    super.dispose();
  }

  Future<void> _pick(KycDocType type) async {
    final s = context.s;
    const types = XTypeGroup(
      label: 'PDF / images',
      extensions: ['pdf', 'jpg', 'jpeg', 'png'],
      mimeTypes: ['application/pdf', 'image/jpeg', 'image/png'],
    );
    final file = await openFile(acceptedTypeGroups: const [types]);
    if (file == null || !mounted) return;
    final size = await file.length();
    if (!mounted) return;
    if (size > _maxBytes) {
      showError(context, s.t('fileTooBig'));
      return;
    }
    setState(() => _uploading = type);
    try {
      await ref
          .read(vendorRepositoryProvider)
          .uploadKycDocument(type, filePath: file.path, fileName: file.name, sizeBytes: size);
      ref.invalidate(vendorKycProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _submit() async {
    final s = context.s;
    if (_crNumber.text.trim().isEmpty || _taxNumber.text.trim().isEmpty) {
      showError(context, s.t('docNumbersRequired'));
      return;
    }
    setState(() => _submitting = true);
    try {
      await ref.read(vendorRepositoryProvider).submitKyc(crNumber: _crNumber.text.trim(), taxNumber: _taxNumber.text.trim());
      ref.invalidate(vendorKycProvider);
      ref.invalidate(vendorProfileProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final kyc = widget.kyc;
    final locked = !kyc.editable;
    final profile = ref.watch(vendorProfileProvider).valueOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Steps(status: kyc.status),
      const SizedBox(height: 16),
      if (kyc.status == KycStatus.verified) ...[
        _Notice(color: context.colors.successBg, fg: context.colors.successText, icon: Icons.verified, text: s.t('kycVerifiedBody')),
        if (profile?.kycReviewedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${s.t('approvalDate')}: ${DateFormat.yMMMd(s.locale.languageCode).format(profile!.kycReviewedAt!)}',
                style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
          ),
      ] else if (kyc.status != KycStatus.unverified)
        KycBanner(kyc: kyc),
      const SizedBox(height: 14),
      for (final type in KycDocType.values) ...[
        _DocSlot(
          type: type,
          doc: kyc.documents[type],
          busy: _uploading == type,
          onPick: locked || _uploading != null ? null : () => _pick(type),
        ),
        if (!locked)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
            child: TextField(
              key: ValueKey('kyc-number-${type.name}'),
              controller: type == KycDocType.commercialRegister ? _crNumber : _taxNumber,
              textDirection: ui.TextDirection.ltr,
              style: AppTheme.mono(size: 14),
              decoration: InputDecoration(
                labelText: type == KycDocType.commercialRegister ? s.t('crNumberLabel') : s.t('taxNumberLabel'),
              ),
            ),
          ),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 4),
      if (!locked)
        FilledButton(
          key: const ValueKey('kyc-submit'),
          onPressed: kyc.hasAllDocuments && !_submitting ? _submit : null,
          child: _submitting
              ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: context.colors.onPrimary))
              : Text(s.t('submitKyc')),
        ),
      if (!locked) ...[
        const SizedBox(height: 10),
        Text(s.t('kycVaultNote'), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
      ],
    ]);
  }
}

Widget _statusChip(BuildContext context, KycStatus status) => StatusChip(
      context.tr('kyc_${status.name}'),
      tone: switch (status) {
        KycStatus.verified => Tone.success,
        KycStatus.pending => Tone.info,
        KycStatus.rejected => Tone.danger,
        KycStatus.unverified || KycStatus.revisionRequested => Tone.warning,
      },
    );

class _Steps extends StatelessWidget {
  const _Steps({required this.status});
  final KycStatus status;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final reached = switch (status) {
      KycStatus.unverified || KycStatus.rejected || KycStatus.revisionRequested => 1,
      KycStatus.pending => 2,
      KycStatus.verified => 3,
    };
    final labels = [s.t('stepUpload'), s.t('stepReview'), s.t('stepVerified')];
    return Row(children: [
      for (var i = 0; i < 3; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: i < reached ? context.colors.primary : context.colors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 5),
            Text(labels[i],
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: i < reached ? FontWeight.w600 : FontWeight.w500,
                  color: i < reached ? context.colors.primaryDark : context.colors.muted,
                )),
          ]),
        ),
      ],
    ]);
  }
}

class _DocSlot extends StatelessWidget {
  const _DocSlot({required this.type, required this.doc, required this.busy, required this.onPick});
  final KycDocType type;
  final KycDocument? doc;
  final bool busy;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final title = type == KycDocType.commercialRegister ? s.t('commercialRegister') : s.t('taxCard');
    final d = doc;
    return AppCard(
      borderColor: d == null ? null : context.colors.success,
      child: Row(children: [
        Icon(d == null ? Icons.upload_file : Icons.task_outlined, color: d == null ? context.colors.muted : context.colors.success),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
              d == null
                  ? s.t('fileHint')
                  : '${d.fileName} · ${d.sizeLabel} · ${DateFormat.MMMd(s.locale.languageCode).format(d.uploadedAt)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: context.colors.muted),
            ),
            if (d?.docNumber != null && d!.docNumber!.isNotEmpty)
              Text('${s.t('documentNumber')}: ${d.docNumber}', style: AppTheme.mono(size: 12, color: context.colors.body)),
          ]),
        ),
        if (busy)
          const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
        else if (onPick != null)
          TextButton(onPressed: onPick, child: Text(d == null ? s.t('upload') : s.t('replace'))),
      ]),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.color, required this.fg, required this.icon, required this.text});
  final Color color;
  final Color fg;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(icon, color: fg),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w500))),
        ]),
      );
}

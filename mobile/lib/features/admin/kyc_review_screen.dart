import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/admin.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';
import 'kyc_queue_screen.dart';

/// The website's "Legal Compliance Checks" (all four before Verify).
const _checkKeys = ['krCheckRegister', 'krCheckTax', 'krCheckActivity', 'krCheckSignatory'];

String _day(DateTime d, S s) => DateFormat.yMMMd(s.locale.languageCode).format(d);

class KycReviewScreen extends ConsumerStatefulWidget {
  const KycReviewScreen({super.key, required this.vendorId});
  final String vendorId;

  @override
  ConsumerState<KycReviewScreen> createState() => _KycReviewScreenState();
}

class _KycReviewScreenState extends ConsumerState<KycReviewScreen> {
  KycDocType _tab = KycDocType.commercialRegister;
  final Set<String> _checks = {};
  bool _busy = false;

  Future<void> _decide(KycReview review, KycStatus status) async {
    final s = context.s;
    String? reason;
    if (status == KycStatus.rejected) {
      reason = await showRejectSheet(
        context,
        title: s.t('rejectTitle', {'title': review.companyName}),
        reasonKeys: const ['reasonUnreadable', 'reasonMismatch', 'reasonExpired', 'reasonOther'],
      );
      if (reason == null) return;
    } else if (status == KycStatus.revisionRequested) {
      reason = await showRejectSheet(
        context,
        title: s.t('krRevisionTitle', {'title': review.companyName}),
        reasonKeys: const ['reasonUnreadable', 'reasonMismatch', 'reasonExpired', 'reasonOther'],
        bodyKey: 'krNotes',
        confirmKey: 'krRequestRevision',
      );
      if (reason == null) return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(adminRepositoryProvider).decideKyc(review.vendorId, status: status, reason: reason);
      ref.invalidate(kycQueueProvider);
      ref.invalidate(adminOverviewProvider);
      ref.invalidate(kycReviewProvider(review.vendorId));
      if (!mounted) return;
      final msg = switch (status) {
        KycStatus.verified => 'vendorVerifiedMsg',
        KycStatus.revisionRequested => 'krRevisionMsg',
        _ => 'rejectedMsg',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t(msg))));
      context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(kycReviewProvider(widget.vendorId));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) =>
          Scaffold(appBar: AppBar(), body: MessageView.error(context, e, () => ref.invalidate(kycReviewProvider(widget.vendorId)))),
      data: (r) {
        final doc = r.kyc.documents[_tab];
        final pending = r.kyc.status == KycStatus.pending;
        return Scaffold(
          appBar: AppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.companyName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('${r.category} · ${r.city}', style: TextStyle(fontSize: 12, color: context.colors.muted)),
            ]),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 14),
                child: Center(child: StatusChip(s.t('kyc_${r.kyc.status.name}'), tone: toneForKyc(r.kyc.status))),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              SegmentedButton<KycDocType>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: KycDocType.commercialRegister, label: Text(s.t('commercialRegister'))),
                  ButtonSegment(value: KycDocType.taxCard, label: Text(s.t('taxCard'))),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
              const SizedBox(height: 12),
              Container(
                height: 300,
                decoration: BoxDecoration(color: context.colors.heroRaised, borderRadius: BorderRadius.circular(16)),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(18),
                child: doc?.url != null && RegExp(r'\.(png|jpe?g)$', caseSensitive: false).hasMatch(doc!.fileName)
                    ? Image.network(doc.url!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(Icons.broken_image, color: context.colors.onHeroMuted))
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(doc == null ? Icons.do_not_disturb_alt : Icons.description_outlined, size: 56, color: context.colors.onHeroMuted),
                        const SizedBox(height: 10),
                        Text(doc?.fileName ?? '—', style: TextStyle(color: context.colors.onHero)),
                        const SizedBox(height: 6),
                        Text(s.t('docPreviewUnavailable'),
                            textAlign: TextAlign.center, style: TextStyle(color: context.colors.onHeroMuted, fontSize: 12)),
                      ]),
              ),
              const SizedBox(height: 12),
              if (doc != null)
                AppCard(
                  key: const ValueKey('kyc-doc-card'),
                  child: Column(children: [
                    _Row(s.t('krRegNumber'), doc.docNumber ?? '—'),
                    if (doc.issueDate != null) ...[const SizedBox(height: 6), _Row(s.t('krIssue'), _day(doc.issueDate!, s))],
                    if (doc.expiryDate != null) ...[
                      const SizedBox(height: 6),
                      _Row(s.t('krExpiry'), '${_day(doc.expiryDate!, s)}${doc.expired ? ' · ${s.t('krExpired')}' : ''}'),
                    ],
                    const SizedBox(height: 6),
                    _Row(s.t('file'), '${doc.fileName} · ${doc.sizeLabel}'),
                    const SizedBox(height: 6),
                    _Row(s.t('uploaded'), DateFormat.yMMMd(s.locale.languageCode).format(doc.uploadedAt)),
                  ]),
                ),
              const SizedBox(height: 12),
              AppCard(
                key: const ValueKey('kyc-profile-card'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(s.t('krProfile'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  _Row(s.t('krCity'), r.city),
                  if (r.establishedYear != null) ...[const SizedBox(height: 6), _Row(s.t('krEstablished'), '${r.establishedYear}')],
                  if ((r.contactPerson ?? '').isNotEmpty) ...[const SizedBox(height: 6), _Row(s.t('krContact'), r.contactPerson!)],
                  if ((r.email ?? '').isNotEmpty) ...[const SizedBox(height: 6), _Row(s.t('email'), r.email!)],
                  if ((r.phone ?? '').isNotEmpty) ...[const SizedBox(height: 6), _Row(s.t('usPhone'), r.phone!)],
                  if (r.submittedAt != null) ...[const SizedBox(height: 6), _Row(s.t('krSubmitted'), stamp(r.submittedAt!, s.locale.languageCode))],
                ]),
              ),
              if (pending) ...[
                const SizedBox(height: 12),
                AppCard(
                  key: const ValueKey('kyc-checks'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.t('krChecks'), style: const TextStyle(fontWeight: FontWeight.w700))),
                    for (final k in _checkKeys)
                      CheckboxListTile(
                        key: ValueKey('check-$k'),
                        value: _checks.contains(k),
                        onChanged: (v) => setState(() => v == true ? _checks.add(k) : _checks.remove(k)),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: context.colors.success,
                        title: Text(s.t(k), style: const TextStyle(fontSize: 14)),
                      ),
                  ]),
                ),
              ],
              if (r.kyc.rejectionReason != null) ...[
                const SizedBox(height: 8),
                Text(r.kyc.rejectionReason!, style: TextStyle(color: context.colors.dangerText)),
              ],
            ],
          ),
          bottomNavigationBar: pending
              ? DecisionBar(
                  busy: _busy,
                  approveLabel: s.t('verifyVendor'),
                  reviseLabel: s.t('krRequestRevision'),
                  // Verifying requires the admin to tick every compliance check.
                  onApprove: _checks.length == _checkKeys.length && r.kyc.hasAllDocuments ? () => _decide(r, KycStatus.verified) : null,
                  onRevise: () => _decide(r, KycStatus.revisionRequested),
                  onReject: () => _decide(r, KycStatus.rejected),
                )
              : null,
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(children: [
        Text(label, style: TextStyle(color: context.colors.muted, fontSize: 13)),
        const SizedBox(width: 12),
        Expanded(child: Text(value, textAlign: TextAlign.end, style: AppTheme.mono(size: 12.5, weight: FontWeight.w500))),
      ]);
}

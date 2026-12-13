import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../notifications/notifications_screen.dart';
import 'kyc_screen.dart';

/// The website's "KYC onboarding gate" (`VendorOnboardingGate.tsx`): a vendor
/// whose company is not VERIFIED sees this instead of every screen except
/// verification and the account. The server enforces the same rule on every
/// call; this only explains it.
class VendorGate extends ConsumerWidget {
  const VendorGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kyc = ref.watch(vendorKycProvider);
    return kyc.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      // When the status cannot be read the screen opens and the server decides.
      error: (_, __) => child,
      data: (k) => k.status == KycStatus.verified ? child : VendorOnboardingGate(kyc: k),
    );
  }
}

class VendorOnboardingGate extends ConsumerWidget {
  const VendorOnboardingGate({super.key, required this.kyc});
  final VendorKyc kyc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final pending = kyc.status == KycStatus.pending;
    final profile = ref.watch(vendorProfileProvider).valueOrNull;
    final lang = s.locale.languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('kycTitle')), actions: const [NotificationBell()]),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(vendorProfileProvider);
          ref.invalidate(vendorKycProvider);
          await ref.read(vendorKycProvider.future);
        },
        child: ListView(
          key: const ValueKey('vendor-gate'),
          padding: const EdgeInsets.all(18),
          children: [
            DecoratedBox(
              decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.lg)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  StatusChip(s.t(pending ? 'gateUnderReview' : 'gateMandatory'), tone: pending ? Tone.warning : Tone.danger, dot: true),
                  const SizedBox(height: 12),
                  Text(s.t('gateTitle'), style: TextStyle(color: c.onHero, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(s.t('gateBody'), style: TextStyle(color: c.onHeroMuted, fontSize: 12.5, height: 1.5)),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            if (pending)
              AppCard(
                key: const ValueKey('gate-under-review'),
                borderColor: c.warning.withValues(alpha: 0.5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.hourglass_top, color: c.warningText),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s.t('docsReceived'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                  ]),
                  const SizedBox(height: 8),
                  Text(s.t('docsReceivedBody'), style: TextStyle(fontSize: 12.5, color: c.body, height: 1.5)),
                  const Divider(height: 24),
                  _Row(
                    s.t('submissionDate'),
                    DateFormat.yMMMd(lang).format(profile?.kycSubmittedAt ?? DateTime.now()),
                  ),
                  _Row(s.t('crNumberLabel'), kyc.documents[KycDocType.commercialRegister]?.docNumber ?? profile?.crNumber ?? '—', mono: true),
                  _Row(s.t('taxNumberLabel'), kyc.documents[KycDocType.taxCard]?.docNumber ?? profile?.taxNumber ?? '—', mono: true),
                ]),
              )
            else ...[
              Text(s.t('kycFormTitle'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 4),
              Text(s.t('kycFormBody'), style: TextStyle(fontSize: 12.5, color: c.muted)),
              const SizedBox(height: 14),
              KycForm(kyc: kyc),
            ],
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.mono = false});
  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
          Text(value, style: mono ? AppTheme.mono(size: 13) : const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
      );
}

/// A photo from the network with a neutral box while it loads or when it
/// cannot (the website's images are remote links).
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, this.width, this.height, this.fit = BoxFit.cover, this.icon = Icons.image_outlined});
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget placeholder() => Container(width: width, height: height, color: c.neutralBg, child: Icon(icon, color: c.muted));
    if (url.trim().isEmpty) return placeholder();
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => placeholder(),
      loadingBuilder: (_, child, progress) => progress == null ? child : placeholder(),
    );
  }
}

/// The website's rounded search box above a list.
class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.hint, required this.onChanged, this.fieldKey});
  final String hint;
  final ValueChanged<String> onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) => TextField(
        key: fieldKey,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search), isDense: true),
      );
}

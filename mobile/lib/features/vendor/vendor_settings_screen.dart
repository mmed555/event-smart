import 'dart:ui' as ui;

import '../../core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// Vendor: "Account & Payout" (website `VendorSettingsView`): availability
/// for bids, the corporate bank account, instant-transfer handles, the payout
/// schedule and the three alert switches. One Save button sends it all.
class VendorSettingsScreen extends ConsumerWidget {
  const VendorSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final payout = ref.watch(vendorPayoutProvider);
    final profile = ref.watch(vendorProfileProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('accountPayout'))),
      body: payout.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(vendorPayoutProvider)),
        data: (settings) => profile.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => MessageView.error(context, e, () => ref.invalidate(vendorProfileProvider)),
          data: (p) => _SettingsForm(settings: settings, profile: p),
        ),
      ),
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({required this.settings, required this.profile});
  final VendorPayoutSettings settings;
  final VendorProfile profile;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  final _form = GlobalKey<FormState>();
  late final _bank = TextEditingController(text: widget.settings.bankName);
  late final _holder = TextEditingController(text: widget.settings.accountHolderName);
  late final _iban = TextEditingController(text: widget.settings.iban);
  late final _swift = TextEditingController(text: widget.settings.swiftCode);
  late final _instapay = TextEditingController(text: widget.settings.instapayHandle);
  late final _wallet = TextEditingController(text: widget.settings.walletNumber);
  late PayoutSchedule _schedule = widget.settings.schedule;
  late bool _available = widget.profile.isAvailable;
  late bool _notifyRfqs = widget.settings.notifyRfqs;
  late bool _notifyQuotes = widget.settings.notifyQuotes;
  late bool _notifyReviews = widget.settings.notifyReviews;
  bool _busy = false;
  bool _copied = false;

  @override
  void dispose() {
    for (final c in [_bank, _holder, _iban, _swift, _instapay, _wallet]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _copyIban() async {
    await Clipboard.setData(ClipboardData(text: _iban.text));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.s;
    setState(() => _busy = true);
    try {
      final repo = ref.read(vendorRepositoryProvider);
      await repo.savePayoutSettings(VendorPayoutSettings(
        bankName: _bank.text.trim(),
        accountHolderName: _holder.text.trim(),
        iban: _iban.text.trim(),
        swiftCode: _swift.text.trim(),
        instapayHandle: _instapay.text.trim(),
        walletNumber: _wallet.text.trim(),
        schedule: _schedule,
        notifyRfqs: _notifyRfqs,
        notifyQuotes: _notifyQuotes,
        notifyReviews: _notifyReviews,
      ));
      if (_available != widget.profile.isAvailable) await repo.updateProfile(widget.profile.copyWith(isAvailable: _available));
      ref.invalidate(vendorPayoutProvider);
      ref.invalidate(vendorProfileProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('settingsSaved'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    String? required(String? v) => (v ?? '').trim().isEmpty ? s.t('required') : null;
    Widget section(IconData icon, Color color, String title, String body, List<Widget> children, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadii.sm)),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                    Text(body, style: TextStyle(fontSize: 11.5, color: c.muted)),
                  ]),
                ),
                if (trailing != null) trailing,
              ]),
              const Divider(height: 24),
              ...children,
            ]),
          ),
        );
    Widget gap() => const SizedBox(height: 12);
    Widget alert(String key, String title, String body, bool value, ValueChanged<bool> onChanged) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: c.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.md), side: BorderSide(color: c.border)),
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              key: ValueKey(key),
              value: value,
              onChanged: onChanged,
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              subtitle: Text(body, style: TextStyle(fontSize: 11.5, color: c.muted)),
            ),
          ),
        );

    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          AppCard(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: _available ? c.success : c.muted, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.t('marketAvailability'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
                  ]),
                  const SizedBox(height: 6),
                  Text(s.t('availabilityBody'), style: TextStyle(fontSize: 12, color: c.muted, height: 1.45)),
                  const SizedBox(height: 4),
                  Text(s.t(_available ? 'availableForBids' : 'temporarilyPaused'),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: _available ? c.successText : c.body)),
                ]),
              ),
              Switch(key: const ValueKey('availability-switch'), value: _available, onChanged: (v) => setState(() => _available = v)),
            ]),
          ),
          const SizedBox(height: 14),
          section(
            Icons.account_balance_outlined,
            c.primary,
            s.t('corporateBank'),
            s.t('corporateBankBody'),
            [
              TextFormField(key: const ValueKey('bank-name'), controller: _bank, validator: required, decoration: InputDecoration(labelText: s.t('bankName'))),
              gap(),
              TextFormField(
                  key: const ValueKey('bank-holder'), controller: _holder, validator: required, decoration: InputDecoration(labelText: s.t('accountHolder'))),
              gap(),
              TextFormField(
                key: const ValueKey('bank-iban'),
                controller: _iban,
                validator: required,
                textDirection: ui.TextDirection.ltr,
                style: AppTheme.mono(size: 14),
                decoration: InputDecoration(
                  labelText: s.t('ibanLabel'),
                  suffixIcon: TextButton.icon(
                    key: const ValueKey('copy-iban'),
                    onPressed: _copyIban,
                    icon: Icon(_copied ? Icons.check : Icons.copy, size: 16),
                    label: Text(_copied ? s.t('copiedValue') : s.t('copyValue')),
                  ),
                ),
              ),
              gap(),
              TextFormField(
                key: const ValueKey('bank-swift'),
                controller: _swift,
                validator: required,
                textDirection: ui.TextDirection.ltr,
                style: AppTheme.mono(size: 14),
                decoration: InputDecoration(labelText: s.t('swiftLabel')),
              ),
              gap(),
              DropdownButtonFormField<PayoutSchedule>(
                key: const ValueKey('payout-schedule'),
                initialValue: _schedule,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.t('payoutSchedule')),
                items: [for (final v in PayoutSchedule.values) DropdownMenuItem(value: v, child: Text(s.t('schedule_${v.name}')))],
                onChanged: (v) => setState(() => _schedule = v ?? _schedule),
              ),
            ],
            trailing: StatusChip(s.t('verifiedCorporate'), tone: Tone.success),
          ),
          section(
            Icons.smartphone_outlined,
            c.success,
            s.t('instantTransfers'),
            s.t('instantTransfersBody'),
            [
              TextFormField(
                key: const ValueKey('instapay'),
                controller: _instapay,
                textDirection: ui.TextDirection.ltr,
                style: AppTheme.mono(size: 14),
                decoration: InputDecoration(labelText: s.t('instapayHandle'), hintText: 'company@instapay'),
              ),
              gap(),
              TextFormField(
                key: const ValueKey('wallet'),
                controller: _wallet,
                keyboardType: TextInputType.phone,
                textDirection: ui.TextDirection.ltr,
                style: AppTheme.mono(size: 14),
                decoration: InputDecoration(labelText: s.t('walletNumber'), hintText: '+20 102 345 6789'),
              ),
            ],
          ),
          section(
            Icons.notifications_outlined,
            c.ai,
            s.t('vendorNotifPrefs'),
            s.t('vendorNotifBody'),
            [
              alert('notif-rfqs', s.t('notifRfqTitle'), s.t('notifRfqBody'), _notifyRfqs, (v) => setState(() => _notifyRfqs = v)),
              alert('notif-quotes', s.t('notifQuoteTitle'), s.t('notifQuoteBody'), _notifyQuotes, (v) => setState(() => _notifyQuotes = v)),
              alert('notif-reviews', s.t('notifReviewTitle'), s.t('notifReviewBody'), _notifyReviews, (v) => setState(() => _notifyReviews = v)),
            ],
          ),
          Text(s.t('settingsApplied'), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c.muted)),
          const SizedBox(height: 10),
          AppButton(
            key: const ValueKey('settings-save'),
            label: s.t('saveAccountSettings'),
            icon: Icons.save_outlined,
            expand: true,
            loading: _busy,
            onPressed: _save,
          ),
          const SizedBox(height: 8),
          AppButton(
            label: s.t('account'),
            icon: Icons.person_outline,
            variant: AppButtonVariant.ghost,
            expand: true,
            onPressed: () => context.go('/v/account'),
          ),
        ],
      ),
    );
  }
}

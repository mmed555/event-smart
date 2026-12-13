import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../models/platform.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

enum _Tab { all, ai, payments, governance }

String _tabKey(_Tab t) => switch (t) {
      _Tab.all => 'stAll',
      _Tab.ai => 'stAi',
      _Tab.payments => 'stPayments',
      _Tab.governance => 'stGovernance',
    };

/// Super Admin: Platform Settings (website AD12): AI model governance,
/// payment sandbox and commission, marketplace rules and maintenance mode.
/// One Save sends every change together, as the website does.
class PlatformSettingsScreen extends ConsumerWidget {
  const PlatformSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(platformSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('navPlatformSettings'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(platformSettingsProvider)),
        data: (settings) => _SettingsForm(initial: settings),
      ),
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({required this.initial});
  final PlatformSettings initial;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  late PlatformSettings _form = widget.initial;
  _Tab _tab = _Tab.all;
  bool _busy = false;

  bool _shows(_Tab t) => _tab == _Tab.all || _tab == t;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final saved = await ref.read(adminRepositoryProvider).saveSettings(_form);
      ref.invalidate(platformSettingsProvider);
      if (!mounted) return;
      setState(() => _form = saved);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.s.t('stSaved')), behavior: SnackBarBehavior.floating));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final f = _form;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 40),
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in _Tab.values)
            ChoiceChip(
              key: ValueKey('settings-tab-${t.name}'),
              label: Text(s.t(_tabKey(t))),
              selected: _tab == t,
              onSelected: (_) => setState(() => _tab = t),
            ),
        ]),
        const SizedBox(height: 14),
        if (_shows(_Tab.ai)) ...[_aiCard(context, f), const SizedBox(height: 14)],
        if (_shows(_Tab.payments)) ...[_paymentsCard(context, f), const SizedBox(height: 14), _financeCard(context, f), const SizedBox(height: 14)],
        if (_shows(_Tab.governance)) ...[_marketplaceCard(context, f), const SizedBox(height: 14), _emergencyCard(context, f), const SizedBox(height: 14)],
        AppButton(key: const ValueKey('settings-save'), label: s.t('stSave'), icon: Icons.save_outlined, loading: _busy, expand: true, onPressed: _busy ? null : _save),
      ],
    );
  }

  // ── cards ──

  Widget _head(BuildContext context, IconData icon, String title, {String? subtitle, Color? color}) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 20, color: color ?? c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
        ]),
        if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle, style: TextStyle(fontSize: 12, color: c.muted))),
      ]),
    );
  }

  Widget _switch(String key, String label, String help, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
        key: ValueKey(key),
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(help, style: TextStyle(fontSize: 12, color: context.colors.muted)),
        value: value,
        onChanged: onChanged,
      );

  Widget _slider(
    String key,
    String label,
    double value,
    double min,
    double max,
    int divisions,
    ValueChanged<double> onChanged, {
    String? help,
    String? hint,
  }) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      Slider(key: ValueKey(key), value: value.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
      if (hint != null) Text(hint, style: TextStyle(fontSize: 11, color: c.muted)),
      if (help != null) Text(help, style: TextStyle(fontSize: 12, color: c.muted)),
    ]);
  }

  Widget _aiCard(BuildContext context, PlatformSettings f) {
    final s = context.s;
    final c = context.colors;
    final temp = f.aiTemperature;
    final mood = temp <= 0.3 ? 'stDeterministic' : (temp <= 0.7 ? 'stBalanced' : 'stCreative');
    return AppCard(
      key: const ValueKey('settings-ai'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(context, Icons.psychology_outlined, s.t('stAiSuite'), subtitle: s.t('stAiSub'), color: c.ai),
        Align(alignment: AlignmentDirectional.centerStart, child: StatusChip(s.t('stConnected', {'n': 118}), tone: Tone.success, dot: true)),
        const SizedBox(height: 12),
        Text(s.t('stPrimaryModel'), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        for (final m in aiModelOptions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              key: ValueKey('model-${m.id}'),
              borderRadius: BorderRadius.circular(AppRadii.md),
              onTap: () => setState(() => _form = f.copyWith(aiModelName: m.id, aiProvider: m.provider)),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: f.aiModelName == m.id ? c.aiSoft : null,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(color: f.aiModelName == m.id ? c.ai : c.border, width: f.aiModelName == m.id ? 1.5 : 1),
                ),
                child: Row(children: [
                  Icon(f.aiModelName == m.id ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: f.aiModelName == m.id ? c.ai : c.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(s.t(m.badgeKey), style: TextStyle(fontSize: 12, color: c.muted)),
                      Text('${s.t('stContext', {'n': m.context})} · ${m.speed}', style: AppTheme.mono(size: 11, color: c.muted, weight: FontWeight.w500)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 6),
        _slider('ai-temperature', '${s.t('stTemperature')}: ${f.aiTemperature.toStringAsFixed(2)} · ${s.t(mood)}', f.aiTemperature, 0, 1, 20,
            (v) => setState(() => _form = f.copyWith(aiTemperature: v)),
            hint: '${s.t('stStrict')}  —  ${s.t('stCreativeEnd')}'),
        _slider('ai-max-tokens', '${s.t('stMaxTokens')}: ${f.aiMaxTokens}', f.aiMaxTokens.toDouble(), 512, 4096, 14,
            (v) => setState(() => _form = f.copyWith(aiMaxTokens: v.round()))),
        _slider('ai-confidence', '${s.t('stFallback')}: ${(f.aiConfidenceThreshold * 100).round()}%', f.aiConfidenceThreshold, 0.5, 0.95, 9,
            (v) => setState(() => _form = f.copyWith(aiConfidenceThreshold: v)),
            help: s.t('stFallbackHelp')),
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(s.t('stFeatureToggles'), style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        _switch('ai-recommend', s.t('stRecommend'), s.t('stRecommendHelp'), f.aiRecommendationEngineEnabled,
            (v) => setState(() => _form = f.copyWith(aiRecommendationEngineEnabled: v))),
        _switch('ai-intent', s.t('stIntent'), s.t('stIntentHelp'), f.aiIntentExtractionEnabled,
            (v) => setState(() => _form = f.copyWith(aiIntentExtractionEnabled: v))),
        _switch('ai-equipment', s.t('stEquipment'), s.t('stEquipmentHelp'), f.aiEquipmentPredictorEnabled,
            (v) => setState(() => _form = f.copyWith(aiEquipmentPredictorEnabled: v))),
        _switch('ai-vendors', s.t('stVendorMatch'), s.t('stVendorMatchHelp'), f.aiVendorMatchingEnabled,
            (v) => setState(() => _form = f.copyWith(aiVendorMatchingEnabled: v))),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.md)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.key, size: 16, color: c.onHeroSuccess),
              const SizedBox(width: 6),
              Expanded(child: Text(s.t('stApiKey'), style: TextStyle(color: c.onHero, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 6),
            Text(f.aiApiKeyMasked, style: AppTheme.mono(size: 12, color: c.onHeroMuted, weight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(s.t('stRateLimit', {'n': f.aiRateLimitPerMin}), style: AppTheme.mono(size: 12, color: c.onHero, weight: FontWeight.w500)),
          ]),
        ),
      ]),
    );
  }

  Widget _paymentsCard(BuildContext context, PlatformSettings f) {
    final s = context.s;
    return AppCard(
      key: const ValueKey('settings-payments'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(context, Icons.credit_card_outlined, s.t('stPaymentGateway')),
        _switch('mock-payment', s.t('stMockPayment'), s.t('stMockPaymentHelp'), f.mockPaymentEnabled,
            (v) => setState(() => _form = f.copyWith(mockPaymentEnabled: v))),
        _slider('gateway-latency', s.t('stGatewayLatency', {'n': f.sandboxGatewayLatencyMs}), f.sandboxGatewayLatencyMs.toDouble(), 100, 2500, 48,
            (v) => setState(() => _form = f.copyWith(sandboxGatewayLatencyMs: v.round())),
            help: s.t('stGatewayLatencyHelp')),
      ]),
    );
  }

  Widget _financeCard(BuildContext context, PlatformSettings f) {
    final s = context.s;
    return AppCard(
      key: const ValueKey('settings-finance'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(context, Icons.payments_outlined, s.t('stFinance')),
        _slider('commission', s.t('stCommission', {'n': f.defaultCommissionPercent.toStringAsFixed(1)}), f.defaultCommissionPercent, 1, 10, 18,
            (v) => setState(() => _form = f.copyWith(defaultCommissionPercent: v)),
            help: s.t('stCommissionHelp')),
        _slider('refund-grace', s.t('stRefundGrace', {'n': f.ticketRefundGraceHours}), f.ticketRefundGraceHours.toDouble(), 12, 120, 9,
            (v) => setState(() => _form = f.copyWith(ticketRefundGraceHours: v.round())),
            help: s.t('stRefundGraceHelp')),
      ]),
    );
  }

  Widget _marketplaceCard(BuildContext context, PlatformSettings f) {
    final s = context.s;
    return AppCard(
      key: const ValueKey('settings-marketplace'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(context, Icons.storefront_outlined, s.t('stMarketplace')),
        _switch('require-kyc', s.t('stRequireKyc'), s.t('stRequireKycHelp'), f.requireKycForRfqs,
            (v) => setState(() => _form = f.copyWith(requireKycForRfqs: v))),
        _switch('allow-vendors', s.t('stAllowVendors'), s.t('stAllowVendorsHelp'), f.allowNewVendorRegistrations,
            (v) => setState(() => _form = f.copyWith(allowNewVendorRegistrations: v))),
      ]),
    );
  }

  Widget _emergencyCard(BuildContext context, PlatformSettings f) {
    final s = context.s;
    return AppCard(
      key: const ValueKey('settings-emergency'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(context, Icons.health_and_safety_outlined, s.t('stEmergency'), color: context.colors.danger),
        _switch('auto-flag', s.t('stAutoFlag'), s.t('stAutoFlagHelp'), f.aiAutoFlagSuspiciousContent,
            (v) => setState(() => _form = f.copyWith(aiAutoFlagSuspiciousContent: v))),
        _switch('maintenance', s.t('stMaintenance'), s.t('stMaintenanceHelp'), f.maintenanceMode,
            (v) => setState(() => _form = f.copyWith(maintenanceMode: v))),
      ]),
    );
  }
}

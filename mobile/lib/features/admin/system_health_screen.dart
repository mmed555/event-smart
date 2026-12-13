import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../models/platform.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// Super Admin: System Telemetry & Health (website AD10). Metric cards,
/// the subsystem matrix, the gate / anti-replay and AI governance boxes and
/// the live event stream, as the website prints them.
class SystemHealthScreen extends ConsumerWidget {
  const SystemHealthScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(systemHealthProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('navSystemHealth')),
        actions: [
          IconButton(
            key: const ValueKey('health-refresh'),
            tooltip: s.t('hlRefresh'),
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(systemHealthProvider),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(systemHealthProvider)),
        data: (h) => RefreshIndicator(
          onRefresh: () => ref.refresh(systemHealthProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 40),
            children: [
              _Ribbon(health: h),
              const SizedBox(height: 14),
              _MetricGrid(health: h),
              const SizedBox(height: 18),
              _Section(title: s.t('hlMatrix'), subtitle: s.t('hlMatrixSub')),
              for (final svc in h.services) Padding(padding: const EdgeInsets.only(bottom: 10), child: _ServiceCard(service: svc)),
              const SizedBox(height: 8),
              _GateBox(health: h),
              const SizedBox(height: 12),
              _AiBox(health: h),
              const SizedBox(height: 18),
              _Section(title: s.t('hlStream'), subtitle: s.t('hlStreamSub')),
              for (final e in h.events) Padding(padding: const EdgeInsets.only(bottom: 10), child: _EventCard(event: e)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 2),
          Text(subtitle, style: TextStyle(fontSize: 12, color: context.colors.muted)),
        ]),
      );
}

class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.health});
  final SystemHealth health;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final ok = health.allHealthy;
    return AppCard(
      key: const ValueKey('health-ribbon'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: c.successBg, borderRadius: BorderRadius.circular(AppRadii.md)),
          child: Icon(Icons.monitor_heart_outlined, color: c.successText),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('hlTitle'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            StatusChip(
              ok
                  ? s.t('hlAllHealthy', {'n': health.services.length})
                  : s.t('hlSomeDown', {'n': health.services.length - health.healthyCount}),
              tone: ok ? Tone.success : Tone.danger,
              dot: true,
            ),
            const SizedBox(height: 6),
            Text(s.t('hlSub'), style: TextStyle(fontSize: 12, color: c.muted)),
          ]),
        ),
      ]),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value, required this.sub, required this.percent, this.unit});
  final IconData icon;
  final String label;
  final String value;
  final String? unit;
  final String sub;
  final int percent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.muted))),
          Icon(icon, size: 18, color: c.primary),
        ]),
        const SizedBox(height: 8),
        Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 4, children: [
          Text(value, style: AppTheme.mono(size: 20)),
          if (unit != null) Text(unit!, style: TextStyle(fontSize: 11, color: c.muted)),
        ]),
        const SizedBox(height: 4),
        Text(sub, style: TextStyle(fontSize: 11, color: c.successText, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ProgressLine(percent: percent),
      ]),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.health});
  final SystemHealth health;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    String num(double v) => NumberFormat('0.0#', 'en').format(v);
    final h = health;
    final tiles = <Widget>[
      _Metric(
          icon: Icons.bolt_outlined,
          label: s.t('hlApiLatency'),
          value: '${h.apiLatencyMs}',
          unit: 'ms',
          sub: s.t('hlSuccessRate', {'n': num(h.apiSuccessRate)}),
          percent: h.apiSuccessRate.round()),
      _Metric(
          icon: Icons.auto_awesome_outlined,
          label: s.t('hlAiService'),
          value: '${h.aiLatencyMs}',
          unit: 'ms',
          sub: s.t('hlUptime', {'n': num(h.aiUptimePercent)}),
          percent: h.aiUptimePercent.round()),
      _Metric(
          icon: Icons.qr_code_2,
          label: s.t('hlGateLatency'),
          value: (h.gateCheckinAvgMs / 1000).toStringAsFixed(2),
          unit: 's',
          sub: s.t('hlGateSla', {'n': num(h.gateSlaSeconds)}),
          percent: (h.gateCheckinAvgMs / (h.gateSlaSeconds * 1000) * 100).round()),
      _Metric(
          icon: Icons.storage_outlined,
          label: s.t('hlDbMemory'),
          value: '${h.dbPoolUsagePercent}%',
          unit: s.t('hlPool'),
          sub: s.t('hlRam', {'n': h.memoryUsagePercent}),
          percent: h.dbPoolUsagePercent),
      _Metric(
          icon: Icons.memory,
          label: s.t('hlRedis'),
          value: '${num(h.redisHitPercent)}%',
          sub: s.t('hlRetrieval', {'n': num(h.redisRetrievalMs)}),
          percent: h.redisHitPercent.round()),
      _Metric(
          icon: Icons.wifi_tethering,
          label: s.t('hlSockets'),
          value: '${h.activeGateSockets}',
          unit: s.t('hlGates'),
          sub: s.t('hlScansPeak', {'n': h.gateThroughputPerMin}),
          percent: 60),
      _Metric(
          icon: Icons.speed,
          label: s.t('hlCpu'),
          value: '${num(h.cpuLoadPercent)}%',
          sub: s.t('hlCpuSub'),
          percent: h.cpuLoadPercent.round()),
      _Metric(
          icon: Icons.lock_outline,
          label: s.t('hlKycVault'),
          value: '${num(h.kycVaultPercent)}%',
          sub: s.t('hlVaultSub'),
          percent: h.kycVaultPercent.round()),
    ];
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 10) / 2;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
    });
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service});
  final ServiceHealth service;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final key = 'hlStatus_${service.ok ? service.status : 'DOWN'}';
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(s.isArabic && service.nameAr.isNotEmpty ? service.nameAr : service.name,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          StatusChip(s.t(key), tone: service.ok ? Tone.success : Tone.danger, dot: true),
        ]),
        const SizedBox(height: 4),
        Text(service.endpoint, style: AppTheme.mono(size: 11, color: c.muted, weight: FontWeight.w500)),
        const SizedBox(height: 2),
        Text(service.tech, style: TextStyle(fontSize: 12, color: c.body)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('${s.t('hlLatency')}: ', style: TextStyle(fontSize: 12, color: c.muted)),
          Text(service.latency, style: AppTheme.mono(size: 13)),
          StatusChip(service.badge),
        ]),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.neutralBg, borderRadius: BorderRadius.circular(AppRadii.md)),
      child: Wrap(spacing: 10, runSpacing: 4, alignment: WrapAlignment.spaceBetween, children: [
        Text(label, style: TextStyle(fontSize: 12, color: c.body)),
        Text(value, style: AppTheme.mono(size: 12, color: color ?? c.ink)),
      ]),
    );
  }
}

class _GateBox extends StatelessWidget {
  const _GateBox({required this.health});
  final SystemHealth health;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final n = NumberFormat.decimalPattern('en');
    return AppCard(
      key: const ValueKey('health-gate'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.qr_code_scanner, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('hlGateArch'), style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
        _Line(s.t('hlActiveSockets'), s.t('hlGatesOnline', {'n': health.activeGateSockets})),
        _Line(s.t('hlScansProcessed'), s.t('hlScansN', {'n': n.format(health.totalCheckinsToday)}), color: c.primary),
        _Line(s.t('hlThroughput'), s.t('hlScansPerMin', {'n': health.gateThroughputPerMin})),
        _Line(s.t('hlReplays'), s.t('hlReplaysValue', {'n': health.replaysRejected}), color: c.successText),
      ]),
    );
  }
}

class _AiBox extends StatelessWidget {
  const _AiBox({required this.health});
  final SystemHealth health;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return AppCard(
      key: const ValueKey('health-ai'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.psychology_outlined, size: 18, color: c.ai),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('hlAiGov'), style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 6),
        Align(alignment: AlignmentDirectional.centerStart, child: StatusChip(s.t('hlStrictAdvisory'), tone: Tone.ai)),
        _Line(s.t('hlSlotAccuracy'), '${NumberFormat('0.0#', 'en').format(health.aiExtractionAccuracy)}%', color: c.aiText),
        _Line(s.t('hlFallback'), s.t('hlFallbackValue'), color: c.successText),
        _Line(s.t('hlBoundary'), s.t('hlBoundaryValue')),
        _Line(s.t('hlTokens'), s.t('hlTokensValue', {'n': health.avgTokensPerQuery})),
      ]),
    );
  }
}

IconData _eventIcon(String type) => switch (type) {
      'gate' => Icons.qr_code_scanner,
      'ai' => Icons.auto_awesome_outlined,
      'db' => Icons.storage_outlined,
      'cache' => Icons.memory,
      'security' => Icons.lock_outline,
      _ => Icons.circle_outlined,
    };

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});
  final TelemetryEvent event;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final arabic = s.isArabic;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(_eventIcon(event.type), size: 20, color: event.success ? c.successText : c.dangerText),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, children: [
              Text(event.time, style: AppTheme.mono(size: 11, color: c.muted)),
              Text(event.latency, style: AppTheme.mono(size: 11, color: c.primary)),
            ]),
            const SizedBox(height: 2),
            Text(arabic && event.titleAr.isNotEmpty ? event.titleAr : event.title, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(arabic && event.detailAr.isNotEmpty ? event.detailAr : event.detail,
                style: TextStyle(fontSize: 12, color: c.body, height: 1.4)),
          ]),
        ),
      ]),
    );
  }
}

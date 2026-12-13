import '../../core/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/service_order.dart';
import '../../widgets/common.dart';

Tone toneForOrder(ServiceOrderStatus s) => switch (s) {
      ServiceOrderStatus.pending => Tone.warning,
      ServiceOrderStatus.accepted || ServiceOrderStatus.inProgress => Tone.info,
      ServiceOrderStatus.completed => Tone.success,
      ServiceOrderStatus.cancelled => Tone.danger,
    };

String orderRoute(ServiceOrder o, {required bool asVendor}) => asVendor ? '/v/order/${o.id}' : '/o/order/${o.id}';

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip(this.status, {super.key});
  final ServiceOrderStatus status;

  @override
  Widget build(BuildContext context) => StatusChip(context.tr('so_${status.name}'), tone: toneForOrder(status));
}

/// A service order in a list. The organizer sees the vendor, the vendor sees
/// the organizer.
class ServiceOrderTile extends StatelessWidget {
  const ServiceOrderTile({super.key, required this.order, required this.asVendor});
  final ServiceOrder order;
  final bool asVendor;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final o = order;
    final needsMe = asVendor && o.status.vendorCanAccept;
    return AppCard(
      borderColor: needsMe ? context.colors.warning : null,
      onTap: () => context.push(orderRoute(o, asVendor: asVendor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(asVendor ? o.eventTitle : o.vendorName,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 8),
          OrderStatusChip(o.status),
        ]),
        const SizedBox(height: 2),
        Text(
          asVendor
              ? '${o.organizerName} · ${o.service}'
              : '${o.eventTitle} · ${o.service}',
          style: TextStyle(fontSize: 12, color: context.colors.muted),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (o.milestones.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Text(s.t('completion'), style: TextStyle(fontSize: 11.5, color: context.colors.muted))),
            Text('${o.progressPercent}%', style: AppTheme.mono(size: 12)),
          ]),
          const SizedBox(height: 4),
          ProgressLine(percent: o.progressPercent),
          const SizedBox(height: 4),
          Text(s.t('milestonesDone', {'done': o.milestones.where((m) => m.completed).length, 'total': o.milestones.length}),
              style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Text(o.code, style: AppTheme.mono(size: 11.5, weight: FontWeight.w500, color: context.colors.muted)),
          if (needsMe) ...[
            const SizedBox(width: 8),
            Text(s.t('awaitingYou'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.colors.warningText)),
          ],
          const Spacer(),
          Text(money(o.total), style: AppTheme.mono(size: 14)),
        ]),
        if (asVendor && o.paidAmount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(s.t('advanceReceived', {'amount': money(o.paidAmount)}), style: TextStyle(fontSize: 11.5, color: context.colors.successText)),
          ),
      ]),
    );
  }
}

/// Pending acceptance -> accepted -> in progress -> completed, with the time
/// each step was reached. A cancelled order shows why it closed.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.order});
  final ServiceOrder order;

  static const _steps = [
    (ServiceOrderStatus.pending, 'orderStepPending'),
    (ServiceOrderStatus.accepted, 'orderStepAccepted'),
    (ServiceOrderStatus.inProgress, 'orderStepInProgress'),
    (ServiceOrderStatus.completed, 'orderStepCompleted'),
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final o = order;
    final closedEarly = o.status == ServiceOrderStatus.cancelled;

    // A closed order only lists the steps it actually reached.
    final steps = closedEarly ? _steps.where((st) => o.reachedAt(st.$1) != null).toList() : _steps;
    final rows = <Widget>[];
    for (var i = 0; i < steps.length; i++) {
      final (status, key) = steps[i];
      final at = o.reachedAt(status);
      final done = at != null;
      final isCurrent = status == o.status && status != ServiceOrderStatus.completed;
      final color = !done ? c.border : (isCurrent ? c.primary : c.success);
      final icon = !done ? Icons.radio_button_unchecked : (isCurrent ? Icons.radio_button_checked : Icons.check_circle);
      final nextReached = i + 1 < steps.length && o.reachedAt(steps[i + 1].$1) != null;
      rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Column(children: [
          Icon(icon, size: 20, color: color),
          if (i < steps.length - 1) Container(width: 2, height: 22, color: nextReached ? c.success : c.border),
        ]),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Row(children: [
              Expanded(
                child: Text(s.t(key),
                    style: TextStyle(fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500, color: done ? c.ink : c.muted)),
              ),
              if (at != null) Text(stamp(at, s.locale.languageCode), style: TextStyle(fontSize: 11.5, color: c.muted)),
            ]),
          ),
        ),
      ]));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ...rows,
      if (closedEarly) ...[
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c.dangerBg, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.block, size: 18, color: c.dangerText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s.t('cancelledByOrganizer'),
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.dangerText)),
              ),
              if (o.reachedAt(o.status) != null)
                Text(stamp(o.reachedAt(o.status)!, s.locale.languageCode), style: TextStyle(fontSize: 11.5, color: c.dangerText)),
            ]),
            if ((o.closeReason ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(o.closeReason!, style: TextStyle(fontSize: 13, color: c.dangerText)),
            ],
          ]),
        ),
      ],
    ]);
  }
}

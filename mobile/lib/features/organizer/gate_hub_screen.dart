import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'organizer_home_screen.dart';

/// Organizer: "Live Gate QR Scanner" entry (website `CheckinGateView`).
/// Lists the events whose gate is open with their live counter; each opens
/// the scanner. Other events say why they cannot be scanned yet.
class GateHubScreen extends ConsumerWidget {
  const GateHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(organizerEventsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('liveGateScanner'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerEventsProvider)),
        data: (all) {
          final live = all.where((e) => e.canScan).toList();
          final waiting = all.where((e) => e.status == 'APPROVED' || e.status == 'PENDING_APPROVAL' || e.status == 'DRAFT').toList();
          return RefreshIndicator(
            onRefresh: () => ref.refresh(organizerEventsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(s.t('liveGateScannerBody'), style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
                const SizedBox(height: 12),
                if (live.isEmpty)
                  MessageView(icon: Icons.qr_code_scanner, title: s.t('noLiveGate'), body: s.t('noLiveGateBody'))
                else
                  for (final e in live) Padding(padding: const EdgeInsets.only(bottom: 12), child: LiveCheckInCard(event: e, scanRoute: '/o/scan/${e.id}')),
                if (waiting.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(s.t('gateNotOpen'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 8),
                  for (final e in waiting)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        onTap: () => context.push('/o/command?event=${e.id}'),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(eventDate(e.startsAt, e.startsAt, s.locale.languageCode), style: TextStyle(fontSize: 12, color: context.colors.muted)),
                            ]),
                          ),
                          StatusChip(s.t('status_${e.status}'), tone: OrganizerHomeScreen.toneFor(e.status)),
                        ]),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

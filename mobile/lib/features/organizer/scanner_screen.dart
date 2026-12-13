import 'dart:async';

import '../../core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/mock_repositories.dart';
import '../../models/checkin.dart';
import '../../state/providers.dart';

/// Gate scanner. The phone never decides if a ticket is valid — it sends the
/// scanned token to the server, which checks the signature and status and
/// marks the ticket USED in one transaction (so two gates can't both admit it).
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key, required this.eventId});
  final String eventId;

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _camera = MobileScannerController();
  bool _busy = false;
  CheckInResult? _result;
  Timer? _clear;
  String? _lastValue;
  DateTime _lastAt = DateTime(2000);

  @override
  void dispose() {
    _clear?.cancel();
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final value = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (value == null || value.isEmpty) return;
    // The camera reports the same code many times per second; ignore repeats
    // for 3 s so a second, deliberate scan still shows "already checked in".
    final now = DateTime.now();
    if (value == _lastValue && now.difference(_lastAt) < const Duration(seconds: 3)) return;
    _lastValue = value;
    _lastAt = now;
    _check(qrToken: value);
  }

  Future<void> _check({String? qrToken, String? ticketCode}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(organizerRepositoryProvider)
          .checkIn(widget.eventId, qrToken: qrToken, ticketCode: ticketCode);
      result.outcome == CheckInOutcome.success ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
      if (!mounted) return;
      setState(() => _result = result);
      _clear?.cancel();
      _clear = Timer(const Duration(milliseconds: 2500), () {
        if (mounted) setState(() => _result = null);
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _manualEntry() async {
    final s = context.s;
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('manualEntry')),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(labelText: s.t('ticketCode'), hintText: 'EVQ-2026-TCS-00742'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(s.t('verify')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code != null && code.isNotEmpty) await _check(ticketCode: code);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final snap = ref.watch(attendanceProvider(widget.eventId)).valueOrNull;

    return Scaffold(
      backgroundColor: context.colors.hero,
      appBar: AppBar(
        backgroundColor: context.colors.hero,
        foregroundColor: context.colors.onHero,
        title: Text(s.t('liveCheckin')),
      ),
      body: Column(children: [
        if (snap != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: context.colors.heroRaised, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Row(children: [
                Text('${snap.checkedIn} / ${snap.capacity}', style: AppTheme.mono(size: 20, color: context.colors.onHero)),
                const Spacer(),
                Text('${(snap.ratio * 100).toStringAsFixed(1)}%', style: AppTheme.mono(size: 13, color: context.colors.onHeroSuccess)),
              ]),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: snap.ratio,
                minHeight: 5,
                color: context.colors.onHeroSuccess,
                backgroundColor: context.colors.hero,
              ),
            ]),
          ),
        Expanded(
          child: Stack(children: [
            Positioned.fill(child: MobileScanner(controller: _camera, onDetect: _onDetect)),
            Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  border: Border.all(color: context.colors.onHero, width: 3),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
            // Shows the real camera error code (the default view only says
            // "An unexpected error occurred" in release builds).
            ValueListenableBuilder<MobileScannerState>(
              valueListenable: _camera,
              builder: (context, state, _) => state.error == null
                  ? const SizedBox.shrink()
                  : Positioned(
                      left: 16,
                      right: 16,
                      top: 16,
                      child: Text(
                        'Camera: ${state.error!.errorCode.name}'
                        '${state.error!.errorDetails?.message == null ? '' : ' — ${state.error!.errorDetails!.message}'}',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.colors.onHeroDanger, fontSize: 12),
                      ),
                    ),
            ),
            if (_result != null) Positioned(left: 16, right: 16, bottom: 16, child: _ResultBanner(result: _result!)),
            if (_busy) Center(child: CircularProgressIndicator(color: context.colors.onHero)),
          ]),
        ),
        Container(
          color: context.colors.card,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('alignQr'), style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _camera.toggleTorch(),
                    icon: const Icon(Icons.flashlight_on_outlined, size: 18),
                    label: Text(s.t('torch')),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _manualEntry,
                    icon: const Icon(Icons.keyboard_outlined, size: 18),
                    label: Text(s.t('manualEntry')),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                  ),
                ),
              ]),
              // Demo mode only: lets you test the gate on an emulator with no camera.
              if (AppConfig.useMock) ...[
                const SizedBox(height: 12),
                Text(s.t('simulateScan'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.colors.muted)),
                const SizedBox(height: 6),
                if (MockStore.instance.ticketsFor(widget.eventId).isEmpty)
                  Text(s.t('noTicketsForEvent'), style: TextStyle(fontSize: 12.5, color: context.colors.body))
                else
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final t in MockStore.instance.ticketsFor(widget.eventId))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ActionChip(
                            label: Text(t.code.split('-').last, style: AppTheme.mono(size: 11.5)),
                            onPressed: () => _check(qrToken: t.qrToken),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.result});
  final CheckInResult result;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final (color, icon, title) = switch (result.outcome) {
      CheckInOutcome.success => (context.colors.successFill, Icons.check_circle, s.t('accessGranted')),
      CheckInOutcome.duplicate => (context.colors.warningFill, Icons.history, s.t('alreadyUsed')),
      CheckInOutcome.invalid => (context.colors.dangerFill, Icons.block, s.t('invalidTicket')),
    };
    final detail = [result.holderName, result.ticketTypeName, result.ticketCode].whereType<String>().where((v) => v.isNotEmpty).join(' · ');

    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      elevation: 6,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(icon, color: context.colors.onPrimary, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: TextStyle(color: context.colors.onPrimary, fontWeight: FontWeight.w700, fontSize: 17)),
              if (detail.isNotEmpty) Text(detail, style: TextStyle(color: context.colors.onPrimary, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
    );
  }
}

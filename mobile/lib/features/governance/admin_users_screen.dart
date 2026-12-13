import 'dart:async';

import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import 'package:intl/intl.dart';
import '../../models/governance.dart';
import '../../models/user.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';

/// Super Admin: every account, with search, a role filter and
/// suspend / reactivate (UR-20 "Manage users", "Manage inappropriate accounts").
class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final role = ref.watch(adminUsersRoleProvider);
    final status = ref.watch(adminUsersStatusProvider);
    final async = ref.watch(adminUsersProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('users')),
        actions: [
          IconButton(
            key: const ValueKey('add-user'),
            tooltip: s.t('usAddUser'),
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: () async {
              final created = await showModalBottomSheet<AdminUser>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => const _NewUserSheet(),
              );
              if (created != null) ref.invalidate(adminUsersProvider);
            },
          ),
        ],
      ),
      body: Column(children: [
        Container(
          color: context.colors.card,
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
          child: Column(children: [
            TextField(
              key: const ValueKey('users-search'),
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s.t('searchUsers')),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () => ref.read(adminUsersQueryProvider.notifier).state = v);
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final r in [null, ...UserRole.values])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(r == null ? s.t('all') : s.t('role_${r.name}')),
                      selected: role == r,
                      onSelected: (_) => ref.read(adminUsersRoleProvider.notifier).state = r,
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(spacing: 8, runSpacing: 4, children: [
                for (final st in [null, AccountStatus.active, AccountStatus.suspended])
                  ChoiceChip(
                    key: ValueKey('status-${st?.name ?? 'all'}'),
                    label: Text(st == null ? s.t('usAllStatuses') : s.t('as_${st.name}')),
                    selected: status == st,
                    onSelected: (_) => ref.read(adminUsersStatusProvider.notifier).state = st,
                  ),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => MessageView.error(context, e, () => ref.invalidate(adminUsersProvider)),
            data: (users) => RefreshIndicator(
              onRefresh: () => ref.refresh(adminUsersProvider.future),
              child: users.isEmpty
                  ? ListView(children: [MessageView(icon: Icons.person_search_outlined, title: s.t('noUsers'), body: '')])
                  : ListView.separated(
                      padding: const EdgeInsets.all(18),
                      itemCount: users.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _UserTile(user: users[i]),
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user});
  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final u = user;
    return AppCard(
      onTap: () => showUserSheet(context, u.id),
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: u.suspended ? c.dangerBg : c.primarySoft,
          child: Text(u.name.isEmpty ? '?' : u.name[0],
              style: TextStyle(fontWeight: FontWeight.w700, color: u.suspended ? c.dangerText : c.primary)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(u.organizationName == null ? u.email : '${u.organizationName} · ${u.email}',
                style: TextStyle(fontSize: 12, color: c.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (_activity(s, u).isNotEmpty)
              Text(_activity(s, u),
                  key: ValueKey('activity-${u.id}'), style: AppTheme.mono(size: 11, color: c.body, weight: FontWeight.w500)),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          StatusChip(s.t('role_${u.role.name}'), tone: Tone.info),
          if (u.suspended) ...[const SizedBox(height: 4), StatusChip(s.t('as_suspended'), tone: Tone.danger)],
        ]),
      ]),
    );
  }
}

/// "6 events · EGP 420,000" (the website's Activity column).
String _activity(S s, AdminUser u) {
  final parts = <String>[
    if (u.eventsCount != null) '${u.eventsCount} ${s.t('usEvents')}',
    if (u.bookingsCount != null) '${u.bookingsCount} ${s.t('usTickets')}',
    if (u.rfqsCount != null) '${u.rfqsCount} ${s.t('usQuotes')}',
    if (u.volumeEgp != null) s.t('usVolumeValue', {'n': NumberFormat.decimalPattern('en').format(u.volumeEgp)}),
  ];
  return parts.join(' · ');
}

/// Details of one account, with suspend / reactivate. Used from the users list.
Future<void> showUserSheet(BuildContext context, String userId) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _UserSheet(userId: userId),
    );

class _UserSheet extends ConsumerStatefulWidget {
  const _UserSheet({required this.userId});
  final String userId;

  @override
  ConsumerState<_UserSheet> createState() => _UserSheetState();
}

class _UserSheetState extends ConsumerState<_UserSheet> {
  bool _busy = false;

  Future<void> _act(AdminUser u) async {
    final s = context.s;
    final repo = ref.read(adminRepositoryProvider);
    String? reason;
    if (!u.suspended) {
      reason = await showRejectSheet(context,
          title: s.t('suspendTitle', {'name': u.name}),
          reasonKeys: const ['susFraud', 'susAbuse', 'susFake', 'reasonOther'],
          bodyKey: 'suspendBody',
          confirmKey: 'suspend');
      if (reason == null) return;
    }
    setState(() => _busy = true);
    try {
      u.suspended ? await repo.reactivateUser(u.id) : await repo.suspendUser(u.id, reason: reason!);
      ref.invalidate(adminUsersProvider);
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(SnackBar(content: Text(s.t(u.suspended ? 'userReactivated' : 'userSuspended'))));
      }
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
    // Same list the screen shows; the sheet finds the account in it.
    final u = ref.watch(adminUsersProvider.select((a) => a.valueOrNull?.where((x) => x.id == widget.userId).firstOrNull)) ??
        ref.watch(_userProvider(widget.userId)).valueOrNull;
    if (u == null) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(u.nameFor(s.isArabic), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(u.email, style: TextStyle(color: c.muted)),
          if ((u.phone ?? '').isNotEmpty) Text(u.phone!, style: AppTheme.mono(size: 12, color: c.muted, weight: FontWeight.w500)),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            StatusChip(s.t('role_${u.role.name}'), tone: Tone.info),
            StatusChip(s.t('as_${u.status.name}'), tone: u.suspended ? Tone.danger : Tone.success),
          ]),
          if (u.organizationName != null) ...[const SizedBox(height: 10), Text(u.organizationName!)],
          const SizedBox(height: 12),
          _Fact(s.t('usUserId'), u.id),
          _Fact(s.t('usJoined'), eventDate(u.createdAt, u.createdAt, s.locale.languageCode)),
          _Fact(s.t('usLastActive'), u.lastLogin == null ? s.t('usNever') : eventDate(u.lastLogin!, u.lastLogin!, s.locale.languageCode)),
          if (u.eventsCount != null) _Fact(s.t('usEvents'), '${u.eventsCount}'),
          if (u.bookingsCount != null) _Fact(s.t('usTickets'), '${u.bookingsCount}'),
          if (u.rfqsCount != null) _Fact(s.t('usQuotes'), '${u.rfqsCount}'),
          if (u.volumeEgp != null)
            _Fact(s.t('usVolume'), s.t('usVolumeValue', {'n': NumberFormat.decimalPattern('en').format(u.volumeEgp)})),
          if (u.suspended && (u.suspendReason ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.dangerBg, borderRadius: BorderRadius.circular(12)),
              child: Text(s.t('suspendedBecause', {'reason': u.suspendReason!}), style: TextStyle(color: c.dangerText)),
            ),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Text(s.t('usAudit'), style: const TextStyle(fontWeight: FontWeight.w700))),
            StatusChip(s.t('usRecords', {'n': u.auditLog.length})),
          ]),
          const SizedBox(height: 8),
          if (u.auditLog.isEmpty) Text(s.t('usNoAudit'), style: TextStyle(fontSize: 12.5, color: c.muted)),
          for (final e in u.auditLog)
            Container(
              key: ValueKey('audit-${e.id}'),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: c.neutralBg, borderRadius: BorderRadius.circular(AppRadii.md)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.actionFor(s.isArabic), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Text(e.detailsFor(s.isArabic), style: TextStyle(fontSize: 12, color: c.body)),
                const SizedBox(height: 2),
                Text('${stamp(e.at, s.locale.languageCode)} · ${s.t('usBy', {'name': e.actor})}',
                    style: AppTheme.mono(size: 10.5, color: c.muted, weight: FontWeight.w500)),
              ]),
            ),
          const SizedBox(height: 18),
          if (!u.canBeSuspended)
            Text(s.t('adminNotSuspendable'), style: TextStyle(fontSize: 12.5, color: c.muted))
          else if (u.suspended)
            FilledButton.icon(
              key: const ValueKey('reactivate'),
              style: FilledButton.styleFrom(backgroundColor: c.successFill),
              onPressed: _busy ? null : () => _act(u),
              icon: const Icon(Icons.lock_open),
              label: Text(s.t('reactivate')),
            )
          else
            OutlinedButton.icon(
              key: const ValueKey('suspend'),
              style: OutlinedButton.styleFrom(foregroundColor: c.danger, side: BorderSide(color: c.danger.withValues(alpha: 0.5))),
              onPressed: _busy ? null : () => _act(u),
              icon: const Icon(Icons.block),
              label: Text(s.t('suspend')),
            ),
        ]),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
          const SizedBox(width: 8),
          Flexible(child: Text(value, textAlign: TextAlign.end, style: AppTheme.mono(size: 12.5, weight: FontWeight.w500))),
        ]),
      );
}

/// The website's "Create & Provision New User".
class _NewUserSheet extends ConsumerStatefulWidget {
  const _NewUserSheet();

  @override
  ConsumerState<_NewUserSheet> createState() => _NewUserSheetState();
}

class _NewUserSheetState extends ConsumerState<_NewUserSheet> {
  final _name = TextEditingController();
  final _nameAr = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  UserRole _role = UserRole.attendee;
  bool _active = true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _nameAr, _email, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final s = context.s;
    if (_name.text.trim().isEmpty || _email.text.trim().isEmpty) {
      showError(context, s.t('required'));
      return;
    }
    setState(() => _busy = true);
    try {
      final created = await ref.read(adminRepositoryProvider).createUser(
          NewUser(role: _role, name: _name.text, nameAr: _nameAr.text, email: _email.text, phone: _phone.text, active: _active));
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, created);
      messenger.showSnackBar(SnackBar(content: Text(s.t('usCreated', {'name': created.name})), behavior: SnackBarBehavior.floating));
    } catch (e) {
      if (mounted) showError(context, e);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('usCreateTitle'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(s.t('usCreateSub'), style: TextStyle(color: c.muted, fontSize: 12.5)),
        const SizedBox(height: 14),
        Text(s.t('usRole'), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final r in UserRole.values)
            ChoiceChip(
              key: ValueKey('new-role-${r.name}'),
              label: Text(s.t('role_${r.name}')),
              selected: _role == r,
              onSelected: (_) => setState(() => _role = r),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(key: const ValueKey('new-user-name'), controller: _name, decoration: InputDecoration(labelText: '${s.t('usNameEn')} *')),
        const SizedBox(height: 12),
        TextField(controller: _nameAr, decoration: InputDecoration(labelText: s.t('usNameAr'))),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('new-user-email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: '${s.t('email')} *'),
        ),
        const SizedBox(height: 12),
        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: s.t('usPhone'))),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const ValueKey('new-user-active'),
          contentPadding: EdgeInsets.zero,
          title: Text(s.t('usInitialStatus'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(s.t(_active ? 'usActiveHelp' : 'usSuspendedHelp'), style: TextStyle(fontSize: 12, color: c.muted)),
          value: _active,
          onChanged: (v) => setState(() => _active = v),
        ),
        const SizedBox(height: 10),
        AppButton(
            key: const ValueKey('create-user'), label: s.t('usCreate'), loading: _busy, expand: true, onPressed: _busy ? null : _submit),
      ]),
    );
  }
}

/// One account by id, for the sheet.
final _userProvider = FutureProvider.autoDispose
    .family<AdminUser?, String>((ref, id) async => (await ref.watch(adminRepositoryProvider).users()).where((u) => u.id == id).firstOrNull);

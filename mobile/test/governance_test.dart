import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/features/governance/admin_disputes_screen.dart';
import 'package:eviq_mobile/models/governance.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// UR-20: users and the website's Disputes, against the demo backend.
void main() {
  final store = MockStore.instance;
  final admin = MockAdminRepository();
  final auth = MockAuthRepository();
  final users = MockStore.demoUsers;
  void as(AppUser u) => store.currentUser = u;
  Matcher refusedWith(int code) => throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', code));

  test('the user list covers every role, with search and a role filter', () async {
    as(users[3]);
    final all = await admin.users();
    expect(UserRole.values.every((r) => all.any((u) => u.role == r)), isTrue);
    // INITIAL_ADMIN_USERS: Mona Youssef is the suspended one.
    expect(all.where((u) => u.suspended).map((u) => u.id), ['USR-105']);
    expect(all.firstWhere((u) => u.id == 'USR-105').suspendReason, contains('Repeated cancellation'));

    final organizers = await admin.users(role: UserRole.organizer);
    expect(organizers.every((u) => u.role == UserRole.organizer), isTrue);
    expect((await admin.users(query: 'vendor.audio@demo')).single.id, MockStore.vendorId);
    expect((await admin.users(query: 'fintech forum')).single.organizationName, 'Fintech Forum Egypt');
  });

  test('a suspended account cannot sign in until it is reactivated', () async {
    as(users[3]);
    await expectLater(admin.suspendUser(MockStore.adminId, reason: 'x'), refusedWith(403)); // Super Admin
    await expectLater(admin.suspendUser(MockStore.attendeeId, reason: ' '), refusedWith(422));

    final suspended = await admin.suspendUser(MockStore.attendeeId, reason: 'Fraud or ticket reselling — fake tickets');
    expect(suspended.suspended, isTrue);
    await expectLater(
      auth.signIn(users[0].email, MockStore.demoPassword),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'statusCode', 403)
          .having((e) => e.code, 'code', 'ACCOUNT_SUSPENDED')
          .having((e) => e.message, 'message', contains('fake tickets'))),
    );

    as(users[3]);
    expect((await admin.reactivateUser(MockStore.attendeeId)).suspended, isFalse);
    expect((await auth.signIn(users[0].email, MockStore.demoPassword)).user.id, MockStore.attendeeId);
  });

  test("the disputes are the website's, open first", () async {
    as(users[3]);
    final list = await admin.disputes();
    expect(list.map((d) => d.id).toSet(), {'DISP-2026-07', 'DISP-2026-08', 'DISP-2026-09'});
    expect(list.last.status, DisputeStatus.resolved);
    expect((await admin.overview()).openDisputes, 2);

    final d = await admin.dispute('DISP-2026-08');
    expect(d.type, DisputeType.rfq);
    expect(d.priority, DisputePriority.high);
    expect(d.complainant.role, UserRole.organizer);
    expect(d.respondent.name, 'SoundWave Pro Egypt');
    expect(d.timeline.length, 2);
  });

  test('the admin moves a dispute to in progress, then resolves it with a verdict', () async {
    as(users[3]);
    final inProgress = await admin.updateDispute('DISP-2026-08', status: DisputeStatus.inProgress, note: 'Asked both sides for evidence.');
    expect(inProgress.status, DisputeStatus.inProgress);
    expect(inProgress.timeline.last.message, 'Asked both sides for evidence.');
    expect(inProgress.timeline.last.role, UserRole.superAdmin);

    await expectLater(admin.updateDispute('DISP-2026-08', status: DisputeStatus.resolved), refusedWith(422));
    final resolved = await admin.updateDispute('DISP-2026-08', status: DisputeStatus.resolved, note: '15% SLA credit to the organizer.');
    expect(resolved.status, DisputeStatus.resolved);
    expect(resolved.resolutionNotes, '15% SLA credit to the organizer.');
    await expectLater(admin.updateDispute('DISP-2026-08', status: DisputeStatus.inProgress, note: 'x'), refusedWith(409));
    expect((await admin.overview()).openDisputes, 1);
  });

  test('dispute JSON reads the website shape', () {
    final d = Dispute.fromJson({
      'id': 'DISP-1',
      'title': 'Refund',
      'type': 'refund',
      'status': 'In Progress',
      'priority': 'Critical',
      'complainant': {'name': 'Ahmed', 'role': 'attendee', 'email': 'a@b.eg'},
      'respondent': {'name': 'Org', 'role': 'organizer', 'email': 'o@b.eg'},
      'createdAt': '2026-11-17 18:20',
      'updatedAt': '2026-11-18 10:15',
      'description': 'x',
      'timeline': [
        {'id': 'TL-1', 'author': 'Admin', 'role': 'admin', 'message': 'Noted', 'timestamp': '2026-11-18 10:15'},
      ],
    });
    expect(d.status, DisputeStatus.inProgress);
    expect(d.priority, DisputePriority.critical);
    expect(d.timeline.single.role, UserRole.superAdmin);
    expect(d.createdAt, DateTime(2026, 11, 17, 18, 20));
    expect(disputeStatusToApi(DisputeStatus.inProgress), 'IN_PROGRESS');
  });

  testWidgets('the disputes screen lists open disputes and opens one', (tester) async {
    await initializeDateFormatting('en');
    as(users[3]);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        localizationsDelegates: const [S.delegate, GlobalWidgetsLocalizations.delegate],
        supportedLocales: S.supportedLocales,
        home: const AdminDisputesScreen(),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Disputes & Complaints'), findsOneWidget);
    expect(find.text('Refund dispute on postponed design workshop'), findsNothing); // In Progress tab
    await tester.tap(find.text('In Progress'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Refund dispute on postponed design workshop'), findsOneWidget);
  });
}

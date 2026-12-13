import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/features/organizer/create_event_screen.dart';
import 'package:eviq_mobile/models/booking.dart';
import 'package:eviq_mobile/models/event_draft.dart';
import 'package:eviq_mobile/models/notification.dart';
import 'package:eviq_mobile/models/service_order.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// UR-12: editing events (`PATCH /events/:id`), against the demo backend (the
/// server must enforce the same rules). Organizers do not cancel or delete
/// events: the website has no such action; the Super Admin can suspend a
/// published event.
void main() {
  final store = MockStore.instance;
  final organizer = MockOrganizerRepository();
  final users = MockStore.demoUsers;
  final mona = users[1], admin = users[3];
  store.currentUser = mona;
  Matcher refusedWith(int code) => throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', code));
  String statusOf(String id) => store.organizerEvents.firstWhere((e) => e.id == id).status;

  EventDraft newDraft(String title) => EventDraft()
    ..title = title
    ..description = 'Morning talks and networking.'
    ..venue = 'GrEEK Campus'
    ..address = 'Downtown'
    ..schedule.add(ScheduleSlot(date: DateTime.now().add(const Duration(days: 50))))
    ..tickets.add(TicketTierDraft(name: 'Seat', price: 250, capacity: 120));

  test('what can be edited follows the event lifecycle', () {
    expect(editLevelFor('DRAFT'), EventEditLevel.full);
    expect(editLevelFor('REJECTED'), EventEditLevel.full);
    expect(editLevelFor('APPROVED'), EventEditLevel.limited);
    expect(editLevelFor('PUBLISHED'), EventEditLevel.limited);
    for (final s in ['PENDING_APPROVAL', 'ACTIVE', 'COMPLETED', 'CANCELLED']) {
      expect(editLevelFor(s), EventEditLevel.none, reason: s);
    }
  });

  test("the demo organizer's events are the website's Nile Horizon Events events", () async {
    final mine = await organizer.myEvents();
    expect(mine.map((e) => e.id).toSet(), {'1', '3', '6', '7', '8'});
    expect(mine.every((e) => e.status == 'PUBLISHED'), isTrue);
    final summit = mine.firstWhere((e) => e.id == '1');
    expect(summit.capacity, 1500);
    expect(summit.sold, 1500 - (128 + 24 + 12));
  });

  test('after approval: description, new tiers and more seats only', () async {
    final original = await organizer.eventDraft('1');
    String? check(void Function(EventDraft d) change) {
      final d = original.copy();
      change(d);
      return limitedEditProblem(original, d);
    }

    expect(check((d) => d.description = 'New text'), isNull);
    expect(check((d) => d.tickets.add(TicketTierDraft(name: 'Group', price: 300, capacity: 50))), isNull);
    expect(check((d) => d.tickets.first.capacity += 20), isNull);
    expect(check((d) => d.speakers.add(SpeakerDraft(name: 'New speaker'))), isNull);
    expect(check((d) => d.title = 'Renamed'), 'lockedBasics');
    expect(check((d) => d.venue = 'Elsewhere'), 'lockedBasics');
    expect(check((d) => d.schedule.first.startMinutes += 60), 'lockedSchedule');
    expect(check((d) => d.tickets.first.price += 10), 'lockedTier');
    expect(check((d) => d.tickets.first.capacity -= 1), 'lockedCapacity');
    expect(check((d) => d.tickets.removeAt(0)), 'lockedTierRemoved');
  });

  test('a published event takes allowed edits, attendees see them, and refuses locked ones', () async {
    final d = await organizer.eventDraft('1');
    final vipBefore = store.events['1']!.ticketTypes.firstWhere((t) => t.id == 'tier-2').remaining;
    d.description = 'Updated agenda with a new AI track.';
    d.tickets.firstWhere((t) => t.id == 'tier-2').capacity += 20;
    d.tickets.add(TicketTierDraft(name: 'Group Pass', price: 300, capacity: 50));
    final saved = await organizer.updateEvent('1', d);
    expect(saved.status, 'PUBLISHED');
    expect(saved.capacity, 1570);

    final listed = store.events['1']!;
    expect(listed.description, 'Updated agenda with a new AI track.');
    expect(listed.ticketTypes.firstWhere((t) => t.id == 'tier-2').remaining, vipBefore + 20);
    expect(listed.ticketTypes.firstWhere((t) => t.id == 'tier-2').perks, isNotEmpty); // kept
    expect(listed.ticketTypes.any((t) => t.name == 'Group Pass' && t.remaining == 50), isTrue);

    final renamed = (await organizer.eventDraft('1'))..title = 'Something else';
    await expectLater(organizer.updateEvent('1', renamed), refusedWith(409));
    await expectLater(organizer.updateEvent('1', await organizer.eventDraft('1'), submit: true), refusedWith(409));
  });

  test('drafts can be edited and submitted; events under review cannot be edited', () async {
    final created = await organizer.createEvent(newDraft('Women in Tech Brunch'), submit: false);
    expect(created.status, 'DRAFT');

    final draft = await organizer.eventDraft(created.id);
    draft.title = 'Women in Tech Brunch 2027';
    draft.venue = 'AUC Tahrir';
    expect((await organizer.updateEvent(created.id, draft)).status, 'DRAFT');
    expect((await organizer.eventDraft(created.id)).venue, 'AUC Tahrir');

    final submitted = await organizer.updateEvent(created.id, await organizer.eventDraft(created.id), submit: true);
    expect(submitted.status, 'PENDING_APPROVAL');
    final told = store.notifications[MockStore.adminId]!.first;
    expect(told.type, NotificationType.eventSubmitted);
    expect(told.data['eventTitle'], 'Women in Tech Brunch 2027');

    await expectLater(organizer.updateEvent(created.id, await organizer.eventDraft(created.id)), refusedWith(409));
  });

  test('a rejected event shows the reason and goes back to draft when edited', () async {
    final created = await organizer.createEvent(newDraft('Fintech Forum Egypt'), submit: true);
    store.currentUser = admin;
    await MockAdminRepository().decideEvent(created.id, approve: false, reason: 'Add speakers');
    store.currentUser = mona;
    expect(statusOf(created.id), 'REJECTED');
    expect(store.organizerEvents.firstWhere((e) => e.id == created.id).statusReason, 'Add speakers');
    final d = (await organizer.eventDraft(created.id))..speakers.add(SpeakerDraft(name: 'Hisham Ezz Al-Arab'));
    expect((await organizer.updateEvent(created.id, d)).status, 'DRAFT');
  });

  test("the Super Admin's emergency suspension cancels tickets and orders and tells everyone", () async {
    store.currentUser = admin;
    final adminRepo = MockAdminRepository();
    await expectLater(adminRepo.cancelEvent('1', reason: ' '), refusedWith(422));
    await adminRepo.cancelEvent('1', reason: 'Administrative emergency suspension');
    await expectLater(adminRepo.cancelEvent('1', reason: 'again'), refusedWith(409));

    expect(statusOf('1'), 'CANCELLED');
    expect(store.organizerEvents.firstWhere((e) => e.id == '1').statusReason, 'Administrative emergency suspension');
    final booking = store.bookings.firstWhere((b) => b.code == 'BK-2026-01942');
    expect(booking.status, BookingStatus.cancelled);
    expect(booking.tickets.every((t) => t.status == TicketStatus.cancelled), isTrue);

    final told = store.notifications[MockStore.attendeeId]!.first;
    expect(told.type, NotificationType.eventCancelled);
    expect(told.data['reason'], 'Administrative emergency suspension');

    // The SoundWave order for Tech Summit (ord-101) is released.
    expect(store.serviceOrders.firstWhere((o) => o.id == 'ord-101').status, ServiceOrderStatus.cancelled);
    expect(store.notifications[MockStore.vendorId]!.first.type, NotificationType.serviceOrderUpdated);

    store.currentUser = mona;
    expect((await MockEventRepository().listEvents()).any((e) => e.id == '1'), isFalse);
    await expectLater(organizer.updateEvent('1', await organizer.eventDraft('1')), refusedWith(409));
  });

  testWidgets('editing a published event locks the basics and saves changes only', (tester) async {
    await initializeDateFormatting('en');
    store.currentUser = mona;
    final event = store.organizerEvents.firstWhere((e) => e.id == '3');

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        localizationsDelegates: const [S.delegate, GlobalWidgetsLocalizations.delegate],
        supportedLocales: S.supportedLocales,
        home: CreateEventScreen(editing: event),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('Edit event'), findsOneWidget);
    expect(find.textContaining('This event is published'), findsOneWidget);
    expect(find.text('Save draft'), findsNothing);
    final title = tester.widget<TextField>(find.byType(TextField).first);
    expect(title.enabled, isFalse);
    expect(find.text('Applied AI Workshop: LLMs in Production'), findsOneWidget);
  });
}

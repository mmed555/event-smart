// The Material and Cupertino localization delegates are deprecated with Flutter 3.47 (see lib/core/material.dart).
// ignore_for_file: deprecated_member_use

import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/features/organizer/create_event_screen.dart';
import 'package:eviq_mobile/models/event_draft.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// The website's CreateEventWizardView: cover image, total capacity, daily
/// window, agenda sessions, ticket features and the final review step.
void main() {
  final store = MockStore.instance;
  final organizer = MockOrganizerRepository();
  final admin = MockAdminRepository();
  final users = MockStore.demoUsers;
  final mona = users[1], root = users[3];
  Matcher refusedWith(int code) => throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', code));

  final day1 = DateTime.now().add(const Duration(days: 60));
  DateTime d(int add) => DateTime(day1.year, day1.month, day1.day + add);

  EventDraft fullDraft(String title) => EventDraft()
    ..title = title
    ..description = 'Two days of talks.'
    ..venue = 'CICC'
    ..address = 'Nasr City'
    ..coverImage = 'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=1200'
    ..totalCapacity = 500
    ..schedule.addAll([
      ScheduleSlot(date: d(0), startMinutes: 9 * 60, endMinutes: 18 * 60),
      ScheduleSlot(date: d(1), startMinutes: 10 * 60, endMinutes: 16 * 60),
    ])
    ..tickets.addAll([
      TicketTierDraft(name: 'VIP', price: 650, capacity: 150, perks: ['Reserved seat', 'Lounge']),
      TicketTierDraft(name: 'Regular', price: 250, capacity: 300, perks: ['All sessions']),
    ])
    ..agenda.addAll([
      AgendaDraft(day: 0, minutes: 10 * 60, title: 'Opening keynote', speaker: 'Dr. Karim'),
      AgendaDraft(day: 1, minutes: 11 * 60 + 30, title: 'Cloud panel', speaker: 'Experts'),
    ]);

  group('data', () {
    test('the draft keeps the cover, capacity, sessions on their days and ticket features through JSON', () {
      final back = fullDraft('Round trip').copy();
      expect(back.coverImage, contains('photo-1540575467063'));
      expect((back.totalCapacity, back.capacity, back.ticketCapacity), (500, 500, 450));
      expect(back.agenda.map((a) => (a.day, a.minutes, a.title, a.speaker)).toList(),
          [(0, 600, 'Opening keynote', 'Dr. Karim'), (1, 690, 'Cloud panel', 'Experts')]);
      expect(back.tickets.first.perks, ['Reserved seat', 'Lounge']);
      expect((back.dailyStart, back.dailyEnd), (9 * 60, 18 * 60));
      final json = fullDraft('x').toJson();
      expect(json['coverImage'], isNotEmpty);
      expect(json['capacity'], 500);
      expect((json['agenda'] as List).first, containsPair('speaker', 'Dr. Karim'));
      expect(((json['ticketTypes'] as List).first as Map)['perks'], ['Reserved seat', 'Lounge']);
    });

    test('with no total capacity the event holds what the ticket types hold, and a venue limit above them is kept', () {
      final draft = fullDraft('Cap')..totalCapacity = 0;
      expect(draft.capacity, 450);
      expect(EventDraft.fromJson(draft.toJson()).totalCapacity, 0); // equal to the tickets: not a limit of its own
      expect(EventDraft.fromJson((fullDraft('Cap')..totalCapacity = 800).toJson()).totalCapacity, 800);
    });

    test('ticket types cannot hold more people than the event; the review queue and the published event carry the program', () async {
      store.currentUser = mona;
      await expectLater(organizer.createEvent(fullDraft('Too small')..totalCapacity = 100, submit: false), refusedWith(422));
      final created = await organizer.createEvent(fullDraft('Cairo Cloud Days'), submit: true);
      expect(created.capacity, 500);

      store.currentUser = root;
      final review = await admin.eventReview(created.id);
      expect(review.tiers.map((t) => t.name), ['VIP', 'Regular']);
      expect(review.agenda.map((a) => (a.time, a.title)), [('10:00', 'Opening keynote'), ('11:30', 'Cloud panel')]);
      await admin.decideEvent(created.id, approve: true);

      store.currentUser = mona;
      await organizer.publish(created.id);
      final live = store.events[created.id]!;
      expect(live.imageUrl, contains('photo-1540575467063'));
      expect((live.capacity, live.agenda.length, live.agenda.first.speaker), (500, 2, 'Dr. Karim'));
      expect(live.agenda.last.startsAt, DateTime(d(1).year, d(1).month, d(1).day, 11, 30));
      expect(live.ticketTypes.first.perks, ['Reserved seat', 'Lounge']);

      // After approval seats only go up; the program and the features stay editable.
      final draft = await organizer.eventDraft(created.id);
      expect(limitedEditProblem(draft, draft.copy()..totalCapacity = 450), 'lockedCapacity');
      final edit = draft.copy()
        ..totalCapacity = 700
        ..coverImage = 'https://example.com/new.jpg'
        ..tickets.first.perks.add('Gift bag')
        ..agenda.add(AgendaDraft(day: 1, minutes: 14 * 60, title: 'Closing', speaker: 'Team'));
      expect(limitedEditProblem(draft, edit), isNull);
      await organizer.updateEvent(created.id, edit);
      final after = store.events[created.id]!;
      expect((after.capacity, after.imageUrl, after.agenda.length), (700, 'https://example.com/new.jpg', 3));
      expect(after.ticketTypes.first.perks.last, 'Gift bag');
    });
  });

  group('wizard screen', () {
    testWidgets('five steps: cover, capacity rule, window, ticket features, agenda, review, submit', (tester) async {
      await initializeDateFormatting('en');
      store.currentUser = mona;
      tester.view.physicalSize = const Size(1080, 9000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final event = (await tester.runAsync(() => organizer.createEvent(fullDraft('Draft wizard')..agenda.clear()..totalCapacity = 0, submit: false)))!;

      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          theme: ThemeData(extensions: const [AppPalette.light]),
          localizationsDelegates: const [S.delegate, GlobalWidgetsLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
          supportedLocales: S.supportedLocales,
          home: CreateEventScreen(editing: event),
        ),
      ));
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      Future<void> next() async {
        await tester.tap(find.text('Continue'));
        await settle();
      }

      await settle();
      expect(find.textContaining('Step 1 of 5'), findsOneWidget);
      expect(tester.widget<TextField>(find.descendant(of: find.byKey(const ValueKey('cover-image')), matching: find.byType(TextField))).controller!.text,
          contains('photo-1540575467063'));
      expect(find.byKey(const ValueKey('cover-preview')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('cover-image')), 'https://example.com/cover.jpg');
      await next();

      // Step 2: the venue limit cannot be below the ticket types (150 + 300).
      expect(find.textContaining('Step 2 of 5'), findsOneWidget);
      expect(find.byKey(const ValueKey('window-start')), findsOneWidget);
      expect(find.byKey(const ValueKey('apply-window')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('total-capacity')));
      await tester.enterText(find.byKey(const ValueKey('total-capacity')), '100');
      await tester.pump();
      await next();
      expect(find.text('The ticket types hold more people than the event capacity.'), findsOneWidget);
      expect(find.textContaining('Step 2 of 5'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.enterText(find.byKey(const ValueKey('total-capacity')), '600');
      await tester.pump();
      await next();

      // Step 3: a feature for the first ticket type.
      expect(find.textContaining('Step 3 of 5'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Ticket features').first, 'Lounge access');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.widgetWithText(InputChip, 'Lounge access'), findsOneWidget);
      await next();

      // Step 4: a session with a speaker.
      expect(find.textContaining('Step 4 of 5'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('add-session')));
      await tester.pump();
      expect(find.byKey(const ValueKey('session-day-0')), findsOneWidget); // two days: a day picker
      await tester.enterText(find.byKey(const ValueKey('session-title-0')), 'Opening keynote');
      await tester.enterText(find.byKey(const ValueKey('session-speaker-0')), 'Dr. Karim');
      await next();

      // Step 5: the review.
      expect(find.textContaining('Step 5 of 5'), findsOneWidget);
      expect(find.text('Review before sending'), findsOneWidget);
      expect(find.byKey(const ValueKey('review-problems')), findsNothing);
      expect(find.text('600 seats'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('review-3')), matching: find.text('1'), skipOffstage: false), findsOneWidget); // one session
      expect(find.textContaining('Days: 2'), findsOneWidget);
      expect(find.textContaining('Lounge access'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('review-edit-3')));
      await settle();
      expect(find.textContaining('Step 4 of 5'), findsOneWidget);
      await next();
      await tester.tap(find.text('Submit for approval'));
      await settle();
      await tester.pump(const Duration(seconds: 5));

      final saved = (await tester.runAsync(() => organizer.eventDraft(event.id)))!;
      expect((saved.coverImage, saved.totalCapacity), ('https://example.com/cover.jpg', 600));
      expect(saved.tickets.first.perks, ['Reserved seat', 'Lounge', 'Lounge access']);
      expect(saved.agenda.single.speaker, 'Dr. Karim');
      expect(store.organizerEvents.firstWhere((e) => e.id == event.id).status, 'PENDING_APPROVAL');
    });
  });
}

import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/features/attendee/event_details_screen.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/models/review.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Who may review what, checked against the demo backend (the server must
/// enforce the same rules).
void main() {
  final store = MockStore.instance;
  final reviews = MockReviewRepository();
  final organizer = MockOrganizerRepository();
  void as(AppUser u) => store.currentUser = u;
  final attendee = MockStore.demoUsers[0];
  final org = MockStore.demoUsers[1];
  final vendorUser = MockStore.demoUsers[2];
  const past = MockStore.pastEventId;

  Matcher refusedWith(int code) => throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', code));

  test('an attendee can review an event only after attending it, once', () async {
    as(attendee);
    // Tech Summit is upcoming: the tickets are not used yet.
    expect((await reviews.eventReviews('1')).canReview, isFalse);
    await expectLater(reviews.reviewEvent('1', rating: 5), refusedWith(403));

    // The 2025 AI forum is over and Ahmed's ticket was scanned.
    final before = await reviews.eventReviews(past);
    expect(before.canReview, isTrue);
    expect(before.mine, isNull);
    expect(before.count, 64); // the website's review count
    await expectLater(reviews.reviewEvent(past, rating: 0), refusedWith(422));
    await expectLater(reviews.reviewEvent(past, rating: 4, comment: 'x' * (maxReviewComment + 1)), refusedWith(422));

    final mine = await reviews.reviewEvent(past, rating: 4, comment: '  Great community day  ');
    expect(mine.kind, ReviewKind.event);
    expect(mine.comment, 'Great community day');

    final after = await reviews.eventReviews(past);
    expect(after.canReview, isFalse);
    expect(after.mine?.id, mine.id);
    expect(after.count, before.count + 1);
    await expectLater(reviews.reviewEvent(past, rating: 5), refusedWith(409));
  });

  test('organizers and vendors cannot review events', () async {
    as(org);
    expect((await reviews.eventReviews(past)).canReview, isFalse);
    await expectLater(reviews.reviewEvent(past, rating: 5), refusedWith(403));
  });

  test('an organizer rates the vendor of a completed service order, once', () async {
    as(org);
    // A new order with Nile Vision (rfq-202), not completed yet.
    final order = await organizer.selectQuotation('rfq-202', 'quote-404');
    await expectLater(reviews.reviewServiceOrder(order.id, vendorId: 'ven-4', rating: 5), refusedWith(409));

    // ord-102 is completed and already reviewed on the website.
    final reviewed = await organizer.serviceOrder('ord-102');
    expect(reviewed.canReviewVendor, isFalse);
    await expectLater(reviews.reviewServiceOrder('ord-102', vendorId: 'ven-5', rating: 5), refusedWith(409));

    as(const AppUser(id: 'ven-4', name: 'Nile Vision', email: 'nv@demo.eg', role: UserRole.vendor));
    final vendor = MockVendorRepository();
    await vendor.acceptServiceOrder(order.id);
    await vendor.startServiceOrder(order.id);
    await vendor.completeServiceOrder(order.id);

    as(org);
    final done = await organizer.serviceOrder(order.id);
    expect(done.canReviewVendor, isTrue);
    final before = await reviews.vendorReviews('ven-4');
    final review = await reviews.reviewServiceOrder(done.id, vendorId: 'ven-4', rating: 3, comment: 'Screen was ready but late.');
    expect(review.kind, ReviewKind.vendor);
    expect(review.vendorId, 'ven-4');
    expect(review.serviceOrderId, done.id);

    final updated = await organizer.serviceOrder(done.id);
    expect(updated.review?.id, review.id);
    expect(updated.canReviewVendor, isFalse);
    await expectLater(reviews.reviewServiceOrder(done.id, vendorId: 'ven-4', rating: 5), refusedWith(409));

    // The vendor's rating is recomputed (server-side) from the new review.
    final after = await reviews.vendorReviews('ven-4');
    expect(after.count, before.count + 1);
    expect(after.average, lessThan(before.average));
    expect(after.items.first.id, review.id);
    final listing = (await organizer.marketplace()).firstWhere((v) => v.id == 'ven-4');
    expect(listing.rating, closeTo(after.average, 1e-9));
  });

  test("a vendor sees the reviews they received (the website's three)", () async {
    as(vendorUser);
    final mine = await reviews.vendorReviews(vendorUser.id);
    expect(mine.items.map((r) => r.id), ['rev_1', 'rev_2', 'rev_3']);
    expect(mine.count, 38);
    expect(mine.items.first.reply, startsWith('Thank you Dr. Karim'));
    expect(mine.items.first.valueScore, 4.8);
    expect((await MockVendorRepository().stats()).rating, closeTo(mine.average, 1e-9));
  });

  test('review JSON reads the schema names and the web vendor review', () {
    final r = Review.fromJson({'id': 'r1', 'companyId': 'ven-1', 'ratingOverall': 4, 'qualityScore': 5, 'comment': 'ok'});
    expect(r.rating, 4);
    expect(r.qualityScore, 5);
    expect(r.kind, ReviewKind.vendor);
    final web = Review.fromJson({
      'id': 'rev_9',
      'organizerName': 'Laila Zahran',
      'organizerCompany': 'FinTech Leaders MENA',
      'rating': 4.9,
      'valueRating': 4.9,
      'comment': 'Great',
      'date': '2026-10-18T18:00:00Z',
      'vendorReply': {'text': 'Thanks!', 'date': '2026-10-19T10:00:00Z'},
    });
    expect(web.rating, 5);
    expect(web.reviewerName, 'FinTech Leaders MENA');
    expect(web.reply, 'Thanks!');
    final s = ReviewSummary.fromJson({'averageRating': 4.5, 'totalReviews': 2, 'reviews': [r.toJson()], 'canReview': true});
    expect(s.items.single.rating, 4);
    expect(s.count, 2);
    expect(s.canReview, isTrue);
    expect(s.mine, isNull);
  });

  testWidgets('attendee rates an attended event from its page', (tester) async {
    await initializeDateFormatting('en');
    as(attendee);
    // Fresh event so this test does not depend on the ones above.
    store.reviews.removeWhere((r) => r.eventId == past && r.reviewerName == attendee.name);
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        localizationsDelegates: const [S.delegate, GlobalWidgetsLocalizations.delegate],
        supportedLocales: S.supportedLocales,
        home: const EventDetailsScreen(eventId: past),
      ),
    ));
    await settle();

    expect(find.text('This event has ended.'), findsOneWidget);
    expect(find.text('Checkout'), findsNothing); // ended events cannot be booked
    await tester.scrollUntilVisible(find.byKey(const ValueKey('rate-event')), 200);
    await tester.tap(find.byKey(const ValueKey('rate-event')));
    await settle();

    // Posting needs a star first.
    final post = find.widgetWithText(FilledButton, 'Post review');
    expect(tester.widget<FilledButton>(post).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('star-4')));
    await tester.pump();
    expect(find.text('Very good'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Loved the Flutter track');
    await tester.tap(post);
    await settle();

    expect(find.text('Your review'), findsOneWidget);
    expect(find.text('Loved the Flutter track'), findsOneWidget);
    expect(find.byKey(const ValueKey('rate-event')), findsNothing);
  });
}


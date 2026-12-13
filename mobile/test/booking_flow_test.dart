import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/models/booking.dart';
import 'package:eviq_mobile/models/checkin.dart';
import 'package:eviq_mobile/models/event_draft.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:flutter_test/flutter_test.dart';

/// The same rules the real server must enforce, checked against the demo
/// backend (seeded with the team website's demo data).
void main() {
  final store = MockStore.instance;
  final users = MockStore.demoUsers;
  final attendee = users[0], organizer = users[1], vendorUser = users[2], admin = users[3];
  void as(AppUser u) => store.currentUser = u;
  Matcher refusedWith(int code) => throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', code));

  test('book, pay, then a ticket can only be checked in once', () async {
    as(attendee);
    final bookings = MockBookingRepository();
    final gate = MockOrganizerRepository();

    final pending = await bookings.createBooking('1', {'tier-1': 2});
    expect(pending.status, BookingStatus.pending);
    expect(pending.total, 700); // 2 × Regular Pass 350, computed by the "server"
    expect(pending.expiresAt, isNotNull);

    final paid = await bookings.pay(pending.id, ['Sara Hassan', 'Omar Hassan']);
    expect(paid.status, BookingStatus.confirmed);
    expect(paid.tickets.every((t) => t.qrToken.isNotEmpty), isTrue);

    as(organizer);
    final token = paid.tickets.first.qrToken;
    final first = await gate.checkIn('1', qrToken: token);
    final second = await gate.checkIn('1', qrToken: token);
    final forged = await gate.checkIn('1', qrToken: 'EVQ1.fake.0000');

    expect(first.outcome, CheckInOutcome.success);
    expect(first.holderName, 'Sara Hassan');
    expect(second.outcome, CheckInOutcome.duplicate);
    expect(second.reason, 'ALREADY_USED');
    expect(forged.outcome, CheckInOutcome.invalid);

    // A typed ticket code works too (manual entry).
    final manual = await gate.checkIn('1', ticketCode: paid.tickets.last.code.toLowerCase());
    expect(manual.outcome, CheckInOutcome.success);
  });

  test("the demo attendee's wallet is the website's", () async {
    as(attendee);
    final list = await MockBookingRepository().myBookings();
    expect(list.map((b) => b.code), containsAll(['BK-2026-01942', 'BK-2026-01811', 'BK-2025-00492']));
    final summit = list.firstWhere((b) => b.code == 'BK-2026-01942');
    expect(summit.tickets.map((t) => t.code), ['EVQ-2026-TCS-00744', 'EVQ-2026-TCS-00743', 'EVQ-2026-TCS-00742']);
    expect(summit.total, 1550);
    expect(summit.tickets.last.gate, 'VIP Gate');
    expect(list.firstWhere((b) => b.code == 'BK-2026-01811').status, BookingStatus.pending);
    expect(list.firstWhere((b) => b.code == 'BK-2025-00492').tickets.single.status, TicketStatus.used);
  });

  test('booking survives the offline cache round trip', () async {
    as(attendee);
    final list = await MockBookingRepository().myBookings();
    final restored = Booking.fromJson(list.first.toJson());
    expect(restored.code, list.first.code);
    expect(restored.total, list.first.total);
    expect(restored.tickets.length, list.first.tickets.length);
    expect(restored.tickets.first.qrToken, list.first.tickets.first.qrToken);
    expect(restored.tickets.first.seat, list.first.tickets.first.seat);
  });

  test('a new vendor cannot quote until the admin verifies their KYC', () async {
    final session = await MockAuthRepository().register(
        name: 'Hany Fawzy', email: 'hany@lightbox.eg', password: 'secret123', role: UserRole.vendor, organizationName: 'LightBox Events');
    final me = session!.user.id;
    final vendor = MockVendorRepository();
    expect((await vendor.myKyc()).status, KycStatus.unverified);
    await expectLater(
      vendor.submitQuote('rfq_103', items: const [QuoteItem(name: 'PA', quantity: 1, unitPrice: 1000)], validUntil: DateTime.now(), terms: ''),
      refusedWith(403),
    );

    await expectLater(vendor.submitKyc(), refusedWith(422)); // documents first
    await vendor.uploadKycDocument(KycDocType.commercialRegister, filePath: '/x/cr.pdf', fileName: 'cr.pdf', sizeBytes: 1000);
    await vendor.uploadKycDocument(KycDocType.taxCard, filePath: '/x/tax.pdf', fileName: 'tax.pdf', sizeBytes: 1000);
    expect((await vendor.submitKyc()).status, KycStatus.pending);

    as(admin);
    expect((await MockAdminRepository().kycQueue()).any((r) => r.vendorId == me), isTrue);
    await expectLater(MockAdminRepository().decideKyc(me, status: KycStatus.rejected), refusedWith(422)); // reason needed
    await MockAdminRepository().decideKyc(me, status: KycStatus.verified);
    await MockVendorRepository().addService('Stage wash lighting', 12000, category: 'Stage & Lighting');

    as(organizer);
    final rfq = await MockOrganizerRepository()
        .sendRfq(vendorIds: [me], eventId: '1', service: 'Stage & Lighting', budget: 30000, requirements: 'Stage wash for the main hall');

    as(session.user);
    final quoted = await MockVendorRepository().submitQuote(rfq.id,
        items: const [QuoteItem(name: 'Wash lights', quantity: 12, unitPrice: 1500), QuoteItem(name: 'Operator (days)', quantity: 2, unitPrice: 2500)],
        validUntil: DateTime.now().add(const Duration(days: 7)),
        terms: '50% advance');
    expect(quoted.status, RfqStatus.quoted);
    expect(quoted.quote!.total, 23000); // summed by the server
  });

  test('an event goes draft -> pending -> approved -> published and is listed', () async {
    as(organizer);
    final repo = MockOrganizerRepository();
    final draft = EventDraft()
      ..title = 'Cairo AI Forum'
      ..description = 'A day of applied AI talks.'
      ..venue = 'CICC'
      ..address = 'Nasr City'
      ..schedule.add(ScheduleSlot(date: DateTime.now().add(const Duration(days: 20))))
      ..tickets.add(TicketTierDraft(name: 'Regular', price: 150, capacity: 400))
      ..tickets.add(TicketTierDraft(name: 'VIP', price: 350, capacity: 100, cancellable: true));

    final created = await repo.createEvent(draft, submit: true);
    expect(created.status, 'PENDING_APPROVAL');
    expect(created.capacity, 500);

    as(admin);
    final adminRepo = MockAdminRepository();
    expect((await adminRepo.eventReviews()).any((r) => r.id == created.id && r.isPending), isTrue);
    await expectLater(adminRepo.decideEvent(created.id, approve: false), refusedWith(422)); // a reason is required
    await adminRepo.decideEvent(created.id, approve: true);

    as(organizer);
    expect((await repo.myEvents()).firstWhere((e) => e.id == created.id).status, 'APPROVED');
    await repo.publish(created.id);
    expect((await repo.myEvents()).firstWhere((e) => e.id == created.id).status, 'PUBLISHED');
    expect((await MockEventRepository().listEvents(query: 'cairo ai forum')).single.ticketTypes.length, 2);
  });

  test('the marketplace lists verified vendors with active services, and RFQs reach the invited vendor', () async {
    as(organizer);
    final repo = MockOrganizerRepository();
    final market = await repo.marketplace(eventId: '1');
    expect(market.map((v) => v.id), containsAll([MockStore.vendorId, 'ven-2', 'ven-4', 'ven-5']));
    expect(market.any((v) => v.id == 'KYC-2026-001'), isFalse); // KYC still pending
    expect(market.any((v) => v.id == 'ven-3'), isFalse); // no active service
    expect(market.every((v) => v.services.every((s) => s.active)), isTrue);
    expect(market.firstWhere((v) => v.id == 'ven-4').matchScore, .97); // AI-05 score as on the website

    await expectLater(
        repo.sendRfq(vendorIds: ['KYC-2026-001'], eventId: '1', service: 'Sound & Audio', budget: 1000, requirements: 'x'), refusedWith(403));
    final rfq = await repo.sendRfq(
        vendorIds: [MockStore.vendorId], eventId: '3', service: 'Sound & Audio', budget: 20000, requirements: 'Workshop PA and 4 mics');
    as(vendorUser);
    final inbox = await MockVendorRepository().rfqs();
    expect(inbox.firstWhere((r) => r.id == rfq.id).status, RfqStatus.newRequest);
    expect(inbox.map((r) => r.id), containsAll(['rfq_101', 'rfq_102', 'rfq_103', 'rfq-201']));
    expect(inbox.any((r) => r.id == 'rfq-202'), isFalse); // not invited
  });

  test('selecting a quotation rejects the competing ones', () async {
    as(organizer);
    final repo = MockOrganizerRepository();
    final order = await repo.selectQuotation('rfq-201', 'quote-402');
    expect(order.vendorId, 'ven-2');
    final rfq = (await repo.rfqs()).firstWhere((r) => r.id == 'rfq-201');
    expect(rfq.state, RfqState.awarded);
    expect({for (final q in rfq.quotations) q.id: q.status}, {
      'quote-401': QuotationStatus.rejected,
      'quote-402': QuotationStatus.accepted,
      'quote-403': QuotationStatus.rejected,
    });
    await expectLater(repo.selectQuotation('rfq-201', 'quote-403'), refusedWith(409));

    as(vendorUser);
    expect((await MockVendorRepository().rfq('rfq-201')).status, RfqStatus.lost);
  });

  test('a vendor can hide a service from the marketplace', () async {
    as(vendorUser);
    final vendor = MockVendorRepository();
    final added = await vendor.addService('Stage Monitor Mixes XL', 7000);
    await vendor.updateService(added.id, active: false);
    as(organizer);
    final listing = (await MockOrganizerRepository().marketplace()).firstWhere((v) => v.id == MockStore.vendorId);
    expect(listing.services.any((s) => s.id == added.id), isFalse);
  });
}

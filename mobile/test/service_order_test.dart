import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/models/service_order.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Service order lifecycle (`PATCH /service-orders/:id/status`), checked
/// against the demo backend (the same rules the server must enforce).
void main() {
  final store = MockStore.instance;
  final organizer = MockOrganizerRepository();
  final vendor = MockVendorRepository();
  void asOrganizer() => store.currentUser = MockStore.demoUsers[1];
  void asVendor(String id) =>
      store.currentUser = id == MockStore.vendorId ? MockStore.demoUsers[2] : AppUser(id: id, name: id, email: '$id@demo.eg', role: UserRole.vendor);

  Matcher refusedWith(int code) => throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', code));

  test("the website's orders: the vendor's and the organizer's", () async {
    asVendor(MockStore.vendorId);
    final mine = await vendor.serviceOrders();
    expect(mine.map((o) => o.code), containsAll(['SO-2026-089', 'SO-2026-074', 'ORD-2026-0089']));
    final alex = mine.firstWhere((o) => o.id == 'ord_201');
    expect(alex.status, ServiceOrderStatus.inProgress);
    expect(alex.total, 148000);
    expect(alex.paidAmount, 59200);
    expect(alex.progressPercent, 60);
    expect(alex.milestones.length, 5);

    asOrganizer();
    final ours = await organizer.serviceOrders();
    expect(ours.map((o) => o.id).toSet(), {'ord-101', 'ord-102'});
  });

  test('selecting a quotation creates a service order awaiting the vendor', () async {
    asOrganizer();
    final order = await organizer.selectQuotation('rfq-202', 'quote-404');
    expect(order.status, ServiceOrderStatus.pending);
    expect(order.vendorId, 'ven-4');
    expect(order.total, 58000); // the quotation's proposed price
    expect(order.eventId, '1');
    expect(order.quotationId, 'quote-404');
    expect((await organizer.serviceOrders()).first.id, order.id);
    final rfq = (await organizer.rfqs()).firstWhere((r) => r.id == 'rfq-202');
    expect(rfq.state, RfqState.awarded);
    expect(rfq.quotations.single.status, QuotationStatus.accepted);

    // One contract per RFQ.
    await expectLater(organizer.selectQuotation('rfq-202', 'quote-404'), refusedWith(409));
  });

  test('the vendor accepts, starts and completes; the organizer follows', () async {
    asOrganizer();
    final id = (await organizer.serviceOrders()).firstWhere((o) => o.vendorId == 'ven-4').id;

    asVendor('ven-4');
    await expectLater(vendor.startServiceOrder(id), refusedWith(409)); // must accept first
    expect((await vendor.acceptServiceOrder(id)).status, ServiceOrderStatus.accepted);
    expect((await vendor.startServiceOrder(id)).status, ServiceOrderStatus.inProgress);

    asOrganizer();
    await expectLater(organizer.cancelServiceOrder(id, reason: 'Too late'), refusedWith(409)); // work started

    asVendor('ven-4');
    final done = await vendor.completeServiceOrder(id);
    expect(done.status, ServiceOrderStatus.completed);
    expect(done.progressPercent, 100);
    expect(done.history.map((h) => h.status), [
      ServiceOrderStatus.pending,
      ServiceOrderStatus.accepted,
      ServiceOrderStatus.inProgress,
      ServiceOrderStatus.completed,
    ]);

    asOrganizer();
    expect((await organizer.serviceOrder(id)).status, ServiceOrderStatus.completed);
  });

  test('vendors only see their own orders', () async {
    asVendor(MockStore.vendorId);
    final mine = await vendor.serviceOrders();
    expect(mine.every((o) => o.vendorId == MockStore.vendorId), isTrue);
    await expectLater(vendor.serviceOrder('ord-102'), refusedWith(404)); // Cairo Badge's
  });

  test('the organizer cancels before work starts, with a reason', () async {
    asOrganizer();
    final order = await organizer.selectQuotation('rfq-201', 'quote-403');
    await expectLater(organizer.cancelServiceOrder(order.id, reason: ' '), refusedWith(422));
    final cancelled = await organizer.cancelServiceOrder(order.id, reason: 'Event plans changed — moved online');
    expect(cancelled.status, ServiceOrderStatus.cancelled);
    expect(cancelled.status.isClosed, isTrue);
    expect(cancelled.closeReason, 'Event plans changed — moved online');

    asVendor('ven-3');
    await expectLater(vendor.acceptServiceOrder(order.id), refusedWith(409));
  });

  test('service order JSON: round trip, schema states and the web shapes', () async {
    asOrganizer();
    final o = (await organizer.serviceOrders()).first;
    final back = ServiceOrder.fromJson(o.toJson());
    expect(back.code, o.code);
    expect(back.status, o.status);
    expect(back.history.length, o.history.length);
    expect(back.items.length, o.items.length);

    expect(serviceOrderStatusFromApi('IN_PROGRESS'), ServiceOrderStatus.inProgress);
    expect(serviceOrderStatusToApi(ServiceOrderStatus.pending), 'PENDING');
    expect(serviceOrderStatusFromApi('CONFIRMED'), ServiceOrderStatus.pending); // web organizer view

    // A server that sends no history still gives a one-step timeline.
    final bare = ServiceOrder.fromJson({'id': 'x', 'status': 'ACCEPTED', 'createdAt': '2026-11-01T10:00:00'});
    expect(bare.history.single.status, ServiceOrderStatus.accepted);

    // Web VendorServiceOrderItem.
    final web = ServiceOrder.fromJson({
      'id': 'ord_201',
      'orderNumber': 'SO-2026-089',
      'rfqId': 'rfq_102',
      'quotationId': 'quot_1',
      'eventTitle': 'Alexandria Startup Carnival 2026',
      'organizerName': 'Delta Venture Hub',
      'eventDate': '2026-12-22T10:00:00Z',
      'contractValue': 148000,
      'paidAmount': 59200,
      'status': 'IN_PROGRESS',
      'progressPercent': 60,
      'milestones': [
        {'id': 'm1', 'title': 'Inspection', 'isCompleted': true, 'dueDate': '2026-12-19T12:00:00Z'},
      ],
      'createdAt': '2026-11-18T15:00:00Z',
    });
    expect(web.code, 'SO-2026-089');
    expect(web.total, 148000);
    expect(web.milestones.single.completed, isTrue);
  });
}

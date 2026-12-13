import 'package:dio/dio.dart';
import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/config.dart';
import 'package:eviq_mobile/models/ai.dart';
import 'package:eviq_mobile/models/booking.dart';
import 'package:eviq_mobile/models/checkin.dart';
import 'package:eviq_mobile/models/event.dart';
import 'package:eviq_mobile/models/event_draft.dart';
import 'package:eviq_mobile/models/governance.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:flutter_test/flutter_test.dart';

/// The team contract (mmed555/event-smart, phase1.md §4 and ARCHITECTURE.md):
/// base path, unified envelope, error codes, and the JSON shapes of both the
/// schema (phase1.md §3) and the web prototype (frontend/src/types).
void main() {
  group('base path and envelope', () {
    test('every request goes under /api/v1; Socket.IO on the server root', () {
      expect(AppConfig.withApiPrefix('http://10.0.2.2:5000'), 'http://10.0.2.2:5000/api/v1');
      expect(AppConfig.withApiPrefix('http://10.0.2.2:5000/'), 'http://10.0.2.2:5000/api/v1');
      expect(AppConfig.withApiPrefix('https://api.smartevent.com/api/v1'), 'https://api.smartevent.com/api/v1');
      expect(AppConfig.withApiPrefix('http://host:5000/api'), 'http://host:5000/api/v1');
      expect(AppConfig.serverRoot('https://api.smartevent.com/api/v1/'), 'https://api.smartevent.com');
      expect(AppConfig.withApiPrefix(''), '');
    });

    test('a success envelope gives its data and meta', () {
      final e = ApiEnvelope.parse({
        'success': true,
        'data': [
          {'id': 1}
        ],
        'meta': {'page': 1, 'limit': 20, 'total': 100},
        'error': null,
      });
      expect(e.success, isTrue);
      expect(e.error, isNull);
      expect(asList(e.data).single['id'], 1);
      expect(ApiPage(asList(e.data), e.meta).total, 100);
    });

    test("an error envelope becomes an ApiException with the server's code and message", () {
      final e = ApiEnvelope.parse({
        'success': false,
        'data': null,
        'error': {'code': 'TICKET_ALREADY_USED', 'message': 'هذه التذكرة تم استخدامها للدخول مسبقاً'},
      });
      expect(e.success, isFalse);
      final ex = e.error!.toException(statusCode: 400);
      expect(ex.code, 'TICKET_ALREADY_USED');
      expect(ex.message, 'هذه التذكرة تم استخدامها للدخول مسبقاً');
      expect(ex.statusCode, 400);
    });

    test('an HTTP error with an envelope body shows error.message', () {
      final options = RequestOptions(path: '/bookings');
      final ex = ApiException.fromDio(DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: options, statusCode: 409, data: {
          'success': false,
          'data': null,
          'error': {'code': 'SOLD_OUT', 'message': 'VIP Pass is sold out'},
        }),
      ));
      expect(ex.message, 'VIP Pass is sold out');
      expect(ex.code, 'SOLD_OUT');
      expect(ex.statusCode, 409);
      expect(ex.isNetwork, isFalse);

      final offline = ApiException.fromDio(DioException(requestOptions: options, type: DioExceptionType.connectionError));
      expect(offline.isNetwork, isTrue);
    });

    test('a body without an envelope is taken as data', () {
      expect(asMap(ApiEnvelope.parse({'id': 'x'}).data)['id'], 'x');
      expect(asList({'items': [{'id': 'a'}]}).single['id'], 'a');
    });
  });

  group('roles', () {
    test('attendee | organizer | vendor | admin, as the team API writes them', () {
      expect(roleToString(UserRole.superAdmin), 'admin');
      expect(roleToString(UserRole.vendor), 'vendor');
      expect(roleFromString('admin'), UserRole.superAdmin);
      expect(roleFromString('Admin'), UserRole.superAdmin);
      expect(roleFromString('organizer'), UserRole.organizer);
    });

    test('the signed-in user, from the schema or the web profile', () {
      final u = AppUser.fromJson({
        'id': 'usr_attendee_001',
        'name': 'أحمد حسن',
        'email': 'ahmed@attendee.eg',
        'role': 'attendee',
        'city': 'Cairo',
        'interests': ['Technology', 'Design & Creativity'],
      });
      expect(u.preferences?.categories, ['Technology', 'Design & Creativity']);
      expect(u.city, 'Cairo');
      final v = AppUser.fromJson({'id': 'ven-1', 'name': 'Karim', 'email': 'k@s.eg', 'role': 'vendor', 'companyName': 'SoundWave', 'verificationStatus': 'REVISION_REQUESTED'});
      expect(v.organizationName, 'SoundWave');
      expect(v.kycStatus, KycStatus.revisionRequested);
      final s = AuthSession.fromJson({'user': v.toJson(), 'token': 'jwt', 'refreshToken': 'r'});
      expect(s.token, 'jwt');
      expect(s.refreshToken, 'r');
      expect(s.user.role, UserRole.vendor);
    });
  });

  group('events', () {
    test('the web EventItem shape', () {
      final e = EventItem.fromJson({
        'id': 1,
        'title': 'Tech Summit Cairo 2026',
        'cat': 'Technology',
        'date': 'Mar 14–15, 2026',
        'venue': 'CICC',
        'city': 'Cairo',
        'price': 350,
        'left': 128,
        'capacity': 1500,
        'img': 'https://x/img.jpg',
        'match': 97,
        'status': 'Published',
        'organizer': 'Nile Horizon Events',
        'rating': 4.9,
        'reviewsCount': 342,
        'tiers': [
          {'id': 'tier-1', 'name': 'Regular Pass', 'price': 350, 'capacity': 1000, 'remaining': 128, 'perks': ['Expo Hall']},
        ],
        'agenda': [
          {'id': 'ag-1', 'time': '09:00 - 10:00', 'title': 'Registration', 'stage': 'Gate A'},
        ],
      });
      expect(e.id, '1');
      expect(e.category, 'Technology');
      expect(e.organizerName, 'Nile Horizon Events');
      expect(e.matchScore, .97);
      expect(e.status, 'PUBLISHED');
      expect(e.imageUrl, 'https://x/img.jpg');
      expect(e.ticketTypes.single.remaining, 128);
      expect(e.ticketTypes.single.perks, ['Expo Hall']);
      expect(e.agenda.single.room, 'Gate A');
    });

    test('the schema shape: relations, schedules and available_quantity', () {
      final e = EventItem.fromJson({
        'id': 12,
        'title': 'Cloud Day',
        'category': {'id': 3, 'name': 'Technology'},
        'venue': {'name': 'Nile Ritz', 'city': 'Cairo', 'address': 'Corniche'},
        'organizer': {'userId': 7, 'organizationName': 'Nile Horizon Events'},
        'format': 'HYBRID',
        'status': 'PENDING_APPROVAL',
        'coverImagePath': '/uploads/c.jpg',
        'schedules': [
          {'title': 'Day 1', 'startAt': '2026-12-20T09:00:00', 'endAt': '2026-12-20T17:00:00'},
          {'title': 'Day 2', 'startAt': '2026-12-21T09:00:00', 'endAt': '2026-12-21T16:00:00'},
        ],
        'ticketTypes': [
          {'id': 5, 'name': 'Regular', 'price': 300, 'capacity': 250, 'availableQuantity': 0, 'cancellable': true},
        ],
      });
      expect(e.venue, 'Nile Ritz');
      expect(e.city, 'Cairo');
      expect(e.organizerName, 'Nile Horizon Events');
      expect(e.organizerId, '7');
      expect(e.format, 'HYBRID');
      expect(e.startsAt, DateTime(2026, 12, 20, 9));
      expect(e.endsAt, DateTime(2026, 12, 21, 16));
      expect(e.isMultiDay, isTrue);
      expect(e.ticketTypes.single.soldOut, isTrue);
      expect(e.ticketTypes.single.cancellable, isTrue);
    });

    test('the wizard sends the venue, schedules and ticket types nested', () {
      final d = EventDraft()
        ..title = 'X'
        ..venue = 'CICC'
        ..city = 'Cairo'
        ..schedule.add(ScheduleSlot(date: DateTime(2026, 12, 20)))
        ..tickets.add(TicketTierDraft(name: 'Regular', price: 100, capacity: 50))
        ..sponsors.add('Fawry');
      final j = d.toJson();
      expect(j['venue'], {'name': 'CICC', 'city': 'Cairo', 'address': ''});
      expect((j['schedules'] as List).single, containsPair('startAt', '2026-12-20T09:00:00.000'));
      expect(j['capacity'], 50);
      expect(j['sponsors'], [
        {'name': 'Fawry'}
      ]);
      final back = EventDraft.fromJson(j);
      expect(back.venue, 'CICC');
      expect(back.sponsors, ['Fawry']);
      expect(back.schedule.single.startMinutes, 9 * 60);
    });
  });

  group('tickets and the gate', () {
    test('GET /tickets/me (web DigitalTicket) is grouped into bookings', () {
      final wallet = Booking.fromWallet([
        for (final (id, status) in [('TKT-1', 'Confirmed'), ('TKT-2', 'Used')])
          {
            'id': id,
            'bookingId': 'BK-1',
            'eventId': 1,
            'eventTitle': 'Tech Summit',
            'eventDate': '2026-12-14T09:00:00',
            'venue': 'CICC',
            'city': 'Cairo',
            'seat': 'Row G',
            'tierName': 'Regular Pass',
            'status': status,
            'qrToken': 'signed-$id',
            'attendeeName': 'Ahmed',
            'gate': 'Gate A',
          },
        {'id': 'TKT-3', 'bookingId': 'BK-2', 'eventId': 2, 'eventTitle': 'UX', 'status': 'Reserved', 'qrToken': '', 'tierName': 'Std'},
      ]);
      expect(wallet.length, 2);
      final b1 = wallet.firstWhere((b) => b.id == 'BK-1');
      expect(b1.status, BookingStatus.confirmed);
      expect(b1.tickets.map((t) => t.status), [TicketStatus.confirmed, TicketStatus.used]);
      expect(b1.tickets.first.qrToken, 'signed-TKT-1');
      expect(b1.tickets.first.holderName, 'Ahmed');
      expect(b1.tickets.first.gate, 'Gate A');
      expect(wallet.firstWhere((b) => b.id == 'BK-2').status, BookingStatus.pending);
    });

    test('POST /checkins/verify: contract and web answers, refusals by code', () {
      final ok = CheckInResult.fromJson({'valid': true, 'attendeeName': 'Ahmed', 'ticket': {'ticketCode': 'EVQ-1', 'tierName': 'VIP'}});
      expect(ok.outcome, CheckInOutcome.success);
      expect(ok.holderName, 'Ahmed');
      expect(ok.ticketTypeName, 'VIP');
      expect(CheckInResult.fromJson({'valid': false, 'reason': 'ALREADY_USED'}).outcome, CheckInOutcome.duplicate);
      expect(CheckInResult.fromJson({'valid': false, 'reason': 'FORGED'}).outcome, CheckInOutcome.invalid);
      expect(CheckInResult.fromJson({'valid': true, 'code': 'ADMIT'}).outcome, CheckInOutcome.success);
      expect(CheckInResult.fromJson({'valid': false, 'code': 'DUPLICATE'}).outcome, CheckInOutcome.duplicate);
      expect(CheckInResult.refused(code: 'TICKET_ALREADY_USED').outcome, CheckInOutcome.duplicate);
      expect(CheckInResult.refused(code: 'EXPIRED').outcome, CheckInOutcome.invalid);
    });

    test('attendance_update is { eventId, checkedInCount, totalCapacity }', () {
      final a = AttendanceSnapshot.fromJson({'eventId': 12, 'checkedInCount': 350, 'totalCapacity': 500});
      expect(a.eventId, '12');
      expect(a.ratio, .7);
    });
  });

  group('marketplace', () {
    test('an organizer RFQ with its quotations (web OrganizerRFQPayload + comparison)', () {
      final r = Rfq.fromJson({
        'id': 'rfq-201',
        'rfqCode': 'RFQ-2026-0042',
        'eventId': 1,
        'eventTitle': 'Tech Summit Cairo 2026',
        'eventDate': '2026-06-06',
        'category': 'Sound & Audio',
        'items': [
          {'name': 'Line Array', 'qty': 2, 'unit': 'Sets', 'specs': 'Main hall'}
        ],
        'budgetMax': 50000,
        'deadline': '2026-04-15',
        'status': 'QUOTED',
        'quotationsReceivedCount': 1,
        'quotations': [
          {
            'id': 'quote-401',
            'rfqId': 'rfq-201',
            'vendorId': 'ven-1',
            'vendorName': 'SoundWave Egypt',
            'proposedPrice': 42000,
            'deliveryDays': 1,
            'scopeSummary': 'JBL VTX',
            'paymentTerms': '40% advance',
            'aiMatchScore': 96,
            'status': 'PENDING',
          }
        ],
      });
      expect(r.code, 'RFQ-2026-0042');
      expect(r.state, RfqState.quoted);
      expect(r.budget, 50000);
      expect(r.items.single.quantity, 2);
      final q = r.quotations.single;
      expect(q.total, 42000);
      expect(q.terms, '40% advance');
      expect(q.matchScore, .96);
      expect(q.durationDays, 1);
      expect(r.canAward, isTrue);
    });

    test("a vendor's view: the schema RFQ with its own quotation decides the status", () {
      Rfq rfq(String state, [String? quote]) => Rfq.fromJson({
            'id': 7,
            'requirementsText': 'PA',
            'estimatedBudget': 9000,
            'executionDate': '2026-12-20',
            'status': state,
            if (quote != null) 'myQuotation': {'id': 1, 'proposedPrice': 8000, 'status': quote, 'items': [{'title': 'PA', 'qty': 2, 'unitPrice': 4000}]},
          });
      expect(rfq('OPEN').status, RfqStatus.newRequest);
      expect(rfq('OPEN', 'PENDING').status, RfqStatus.quoted);
      expect(rfq('AWARDED', 'ACCEPTED').status, RfqStatus.accepted);
      expect(rfq('AWARDED', 'REJECTED').status, RfqStatus.lost);
      expect(rfq('AWARDED').status, RfqStatus.lost);
      expect(rfq('EXPIRED').status, RfqStatus.expired);
      expect(rfq('OPEN', 'PENDING').quote!.items.single.lineTotal, 8000);
      expect(const QuoteItem(name: 'PA', quantity: 2, unitPrice: 4000).toJson(), {'title': 'PA', 'qty': 2, 'unitPrice': 4000});
    });

    test('KYC: schema states and the web documents object', () {
      final k = VendorKyc.fromJson({
        'status': 'REVISION_REQUESTED',
        'revisionNotes': 'Expired register',
        'documents': {
          'commercialRegister': {'type': 'commercial_register', 'title': 'CR', 'fileUrl': '/docs/cr.pdf', 'fileSize': '2.4 MB', 'docNumber': 'CR-1'},
          'taxCard': {'type': 'tax_card', 'title': 'Tax', 'fileUrl': '/docs/tax.pdf', 'fileSize': '800 KB'},
        },
      });
      expect(k.status, KycStatus.revisionRequested);
      expect(k.editable, isTrue);
      expect(k.hasAllDocuments, isTrue);
      expect(k.rejectionReason, 'Expired register');
      expect(k.documents[KycDocType.commercialRegister]!.sizeLabel, '2.4 MB');
      expect(k.documents[KycDocType.taxCard]!.url, '/docs/tax.pdf');
      expect(kycToApi(KycStatus.verified), 'VERIFIED');
    });

    test('a vendor service: schema company_services and web VendorServiceItem', () {
      final s = VendorService.fromJson({'id': 1, 'service': {'name': 'Line array'}, 'pricingReference': 18000, 'isAvailable': false});
      expect(s.name, 'Line array');
      expect(s.fromPrice, 18000);
      expect(s.active, isFalse);
      final w = VendorService.fromJson({'id': 'srv_1', 'title': 'Concert Audio', 'category': 'Sound & Acoustics', 'basePrice': 35000, 'isActive': true});
      expect(w.name, 'Concert Audio');
      expect(w.fromPrice, 35000);
      expect(w.active, isTrue);
    });
  });

  group('admin and AI', () {
    test('the web AdminUserItem: active false is a suspended account', () {
      final u = AdminUser.fromJson({
        'id': 'USR-105',
        'name': 'Mona Youssef',
        'email': 'mona.y@cairoevents.co',
        'role': 'vendor',
        'active': false,
        'joinedDate': '2026-05-21',
        'suspendedReason': 'Repeated cancellations',
      });
      expect(u.suspended, isTrue);
      expect(u.suspendReason, 'Repeated cancellations');
      expect(AdminUser.fromJson({'id': 1, 'role': 'admin', 'status': 'ACTIVE'}).canBeSuspended, isFalse);
      expect(accountStatusToApi(AccountStatus.suspended), 'SUSPENDED');
    });

    test('AI chat: AISlots in and out, suggested ids', () {
      expect(slotsToApi({'domain': 'Technology', 'budget': '500', 'city': 'Cairo'}),
          {'category': 'Technology', 'budgetMax': 500, 'city': 'Cairo'});
      final r = AiReply.fromJson({
        'reply': 'I found matching events',
        'extractedSlots': {'category': 'Technology', 'city': 'Cairo', 'budgetMax': 500},
        'suggestedEventIds': [1, 2],
      });
      expect(r.slots, {'domain': 'Technology', 'city': 'Cairo', 'budget': '500'});
      expect(r.suggestedEventIds, ['1', '2']);
      expect(r.events, isEmpty);
    });
  });
}

import '../models/admin.dart';
import '../models/ai.dart';
import '../models/booking.dart';
import '../models/checkin.dart';
import '../models/event.dart';
import '../models/event_draft.dart';
import '../models/governance.dart';
import '../models/notification.dart';
import '../models/organizer.dart';
import '../models/platform.dart';
import '../models/review.dart';
import '../models/service_order.dart';
import '../models/user.dart';
import '../models/vendor.dart';

/// The app talks only to these interfaces. There are two implementations:
/// [mock_repositories.dart] (demo data mirrored from the team website, no
/// server) and [http_repositories.dart] (the team backend,
/// profKarim22/event-smart-backend `docs/openapi.json`).
/// docs/TEAM_CONTRACT_GAPS.md lists what the backend does not have.

abstract class AuthRepository {
  /// `POST /auth/login`.
  Future<AuthSession> signIn(String email, String password);

  /// `POST /auth/register`. Only attendee, organizer and vendor can register;
  /// Super Admin accounts are created by the platform team.
  /// Null when the account must verify its email before signing in (the
  /// team backend); the demo signs the new account in at once.
  Future<AuthSession?> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? organizationName,
  });

  /// `POST /auth/forgot-password`: the server emails a 6-digit code.
  Future<void> requestPasswordReset(String email);

  /// `POST /auth/verify-email` with the 6-digit code (activates the account).
  /// 400 with `error.code: INVALID_CODE` when it is wrong or expired.
  Future<void> verifyEmail({required String email, required String code});

  /// Sends a new verification code (GAP: not in the team contract yet,
  /// docs/TEAM_CONTRACT_GAPS.md).
  Future<void> resendVerification(String email);

  /// `POST /auth/reset-password` with the code from the email as the token.
  /// 400 `INVALID_CODE`, 422 for a weak password.
  Future<void> resetPassword({required String email, required String code, required String newPassword});
}

/// The signed-in user's own account (`/users/me`). Email and role never change here.
abstract class AccountRepository {
  Future<AppUser> me();

  /// Name, organization / company name and (attendees) preferences. A
  /// vendor's company name is locked (409) while KYC is PENDING or VERIFIED.
  Future<AppUser> updateProfile({required String name, String? organizationName, AttendeePreferences? preferences, ProfileDetails? details});

  /// Profile photo (GAP: no endpoint in the contract). [filePath] is a picked image.
  Future<AppUser> uploadAvatar({required String filePath, required String fileName});
  Future<AppUser> removeAvatar();

  /// `GET /users/me/notification-preferences`.
  Future<NotificationPreferences> notificationPreferences();

  /// `PATCH /users/me/notification-preferences`; answers the saved values.
  Future<NotificationPreferences> updateNotificationPreferences(NotificationPreferences next);

  /// 403 when [current] is wrong, 422 when [next] is too weak.
  Future<void> changePassword({required String current, required String next});
}

/// Filters of `GET /events` (web `EventFilterParams`: `q`, `category`, `city`, `date`).
/// [date] is `weekend` or `month`.
abstract class EventRepository {
  /// `GET /events` (published events).
  Future<List<EventItem>> listEvents({String? query, String? category, String? city, String? date});

  /// The ids of the signed-in attendee's saved events (schema FAVORITES).
  Future<Set<String>> favorites();

  /// Saves or unsaves an event.
  Future<void> setFavorite(String eventId, bool saved);

  /// AI-03 recommendations for the signed-in attendee.
  Future<List<EventItem>> recommended();
  Future<EventItem> getEvent(String id);

  /// `POST /events/:id/waiting-list`. Returns the attendee's position.
  Future<int> joinWaitingList(String eventId, String ticketTypeId);
}

abstract class BookingRepository {
  /// `POST /bookings`: a PENDING booking holding the seats until `expiresAt`.
  Future<Booking> createBooking(String eventId, Map<String, int> quantities);

  /// `POST /bookings/:id/pay` (mock gateway). On success the booking is
  /// CONFIRMED and tickets (with signed QR tokens) are issued, one per name.
  Future<Booking> pay(String bookingId, List<String> holderNames);

  /// The ticket wallet (`GET /tickets/me`), grouped by booking.
  Future<List<Booking>> myBookings();

  /// `POST /bookings/:id/cancel`, refunded by the event's policy.
  Future<void> cancelBooking(String bookingId);
}

abstract class OrganizerRepository {
  Future<List<OrganizerEvent>> myEvents();

  /// `POST /events/:id/submit`: DRAFT/REJECTED -> PENDING_APPROVAL.
  Future<void> submitForApproval(String eventId);

  /// `POST /events/:id/cancel` with a reason: CANCELLED. The server refunds
  /// the tickets and tells their holders and the hired vendors.
  Future<void> cancelEvent(String eventId, {required String reason});

  /// `POST /events/:id/publish`: APPROVED -> PUBLISHED.
  Future<void> publish(String eventId);

  /// `POST /checkins/verify` with a scanned QR token (or a typed ticket code).
  Future<CheckInResult> checkIn(String eventId, {String? qrToken, String? ticketCode});

  /// The tickets sold for this organizer's events with their holders and
  /// gate status (GAP: no endpoint in the contract). [eventId] limits it to
  /// one event.
  Future<List<AttendeeRecord>> attendees({String? eventId});

  /// `POST /logistics/suggest` (AI service, FR O13-O14): the equipment and
  /// services an event of this size needs, with estimated costs.
  Future<List<LogisticsItem>> logisticsPlan(LogisticsRequest request);

  /// Current count first, then live updates (Socket.IO `attendance_update`).
  Stream<AttendanceSnapshot> watchAttendance(String eventId);

  /// `POST /events` (DRAFT), then `POST /events/:id/submit` when [submit].
  Future<OrganizerEvent> createEvent(EventDraft draft, {required bool submit});

  /// `GET /events/:id`, as wizard data for editing.
  Future<EventDraft> eventDraft(String eventId);

  /// `PATCH /events/:id`. What may change depends on the status
  /// ([editLevelFor]); the server refuses anything else with 409. [submit]
  /// is only for DRAFT / REJECTED events (-> PENDING_APPROVAL).
  Future<OrganizerEvent> updateEvent(String eventId, EventDraft draft, {bool submit = false});

  /// Verified execution companies, ranked by AI match (AI-05) for [eventId] if given.
  Future<List<VendorListing>> marketplace({String? query, String? category, String? eventId});

  /// `POST /rfq`: a request for quotations, sent to the invited vendors.
  Future<Rfq> sendRfq({
    required List<String> vendorIds,
    required String eventId,
    required String service,
    required int budget,
    required String requirements,
    DateTime? deadline,
    List<RfqItem> items = const [],
  });

  /// This organizer's RFQs (`GET /rfq`), each with its quotations
  /// (`GET /rfq/:id/quotations`).
  Future<List<Rfq>> rfqs();

  /// `PATCH /rfq/:id/select-vendor`: the chosen quotation wins, the others
  /// are rejected, and the server creates the contract and its service order.
  Future<ServiceOrder> selectQuotation(String rfqId, String quotationId);

  /// Service orders for this organizer's events, newest first.
  Future<List<ServiceOrder>> serviceOrders();
  Future<ServiceOrder> serviceOrder(String id);

  /// `PATCH /service-orders/:id/status` -> CANCELLED (PENDING / ACCEPTED only).
  Future<ServiceOrder> cancelServiceOrder(String id, {required String reason});
}

abstract class AiRepository {
  /// `POST /ai/chat` (the backend forwards it to the AI service, ADR-0002).
  Future<AiReply> chat(String message, {List<ChatMessage> history = const [], Map<String, String> slots = const {}, String? language});
}

abstract class VendorRepository {
  Future<VendorStats> stats();
  Future<VendorKyc> myKyc();

  /// The company's public profile (`GET /companies/:id` with its own id).
  Future<VendorProfile> profile();

  /// Saves what the website's "Edit company profile" form edits, and the
  /// availability switch of the settings tab.
  Future<VendorProfile> updateProfile(VendorProfile next);

  /// Bank account, instant-payment handles, schedule and alert switches.
  Future<VendorPayoutSettings> payoutSettings();
  Future<VendorPayoutSettings> savePayoutSettings(VendorPayoutSettings next);

  /// Picks one document. It is sent with the other one by [submitKyc].
  Future<VendorKyc> uploadKycDocument(KycDocType type, {required String filePath, required String fileName, required int sizeBytes});

  /// `POST /companies/kyc` with both documents and their numbers: -> PENDING.
  Future<VendorKyc> submitKyc({String? crNumber, String? taxNumber});

  /// RFQs this vendor was invited to (`GET /rfq`), with its own quotation.
  Future<List<Rfq>> rfqs();
  Future<Rfq> rfq(String id);

  /// `POST /quotations`. The server rejects this unless the vendor is
  /// VERIFIED and the RFQ is still open.
  Future<Rfq> submitQuote(
    String rfqId, {
    required List<QuoteItem> items,
    required DateTime validUntil,
    required String terms,
    String scope = '',
    int? durationDays,
    int? depositPercent,
  });

  /// Takes back a quotation that is still PENDING (the website's "Withdraw").
  Future<void> withdrawQuote(String rfqId);

  /// Service orders addressed to this vendor, newest first.
  Future<List<ServiceOrder>> serviceOrders();
  Future<ServiceOrder> serviceOrder(String id);

  /// PENDING -> ACCEPTED.
  Future<ServiceOrder> acceptServiceOrder(String id);

  /// ACCEPTED -> IN_PROGRESS (work on the event has started).
  Future<ServiceOrder> startServiceOrder(String id);

  /// IN_PROGRESS -> COMPLETED.
  Future<ServiceOrder> completeServiceOrder(String id);

  /// `CRUD /companies/services`.
  Future<List<VendorService>> services();
  Future<VendorService> addService(
    String name,
    int fromPrice, {
    String category = '',
    String description = '',
    int? maxPrice,
    String? unitLabel,
    String nameAr = '',
    PricingModel pricingModel = PricingModel.daily,
    int? turnaroundDays,
    List<String> features = const [],
    String imageUrl = '',
  });

  /// Only the given fields change (the switch and the price box send one;
  /// the edit form sends all).
  Future<VendorService> updateService(
    String id, {
    bool? active,
    int? fromPrice,
    String? name,
    String? nameAr,
    String? category,
    String? description,
    int? maxPrice,
    PricingModel? pricingModel,
    int? turnaroundDays,
    List<String>? features,
    String? imageUrl,
  });
  Future<void> deleteService(String id);
}

/// Ratings and reviews. Who may review what is decided by the server:
/// an attendee rates an event after attending it (a USED ticket), an
/// organizer rates the vendor of a COMPLETED service order. One review each,
/// not editable.
abstract class ReviewRepository {
  /// Reviews of an event, with the signed-in attendee's own review and
  /// whether they may still write one.
  Future<ReviewSummary> eventReviews(String eventId);

  /// Attendee. 403 unless they attended, 409 if already reviewed.
  Future<Review> reviewEvent(String eventId, {required int rating, String comment = ''});

  /// Organizer: `POST /companies/:vendorId/reviews` for a COMPLETED order.
  Future<Review> reviewServiceOrder(String orderId, {required String vendorId, required int rating, String comment = ''});

  /// Vendor: the company's public answer to a review it received (the
  /// website's "Reply to review"). One answer per review.
  Future<Review> replyToReview(String reviewId, String text);

  /// A vendor's rating and recent reviews (`GET /companies/:id`). The
  /// vendor reads its own with its user id.
  Future<ReviewSummary> vendorReviews(String vendorId);
}

/// In-app notifications for the signed-in user (UR-19).
abstract class NotificationRepository {
  Future<NotificationFeed> feed();
  Future<void> markRead(String id);
  Future<void> markAllRead();

  /// New notifications as they arrive (Socket.IO `notification`).
  Stream<AppNotification> watch();
}

abstract class AdminRepository {
  /// `GET /admin/analytics`.
  Future<AdminOverview> overview();
  Future<List<EventReview>> eventReviews();
  Future<EventReview> eventReview(String id);

  /// `POST /admin/events/:id/review`. A rejection always carries a reason;
  /// the organizer sees it.
  Future<EventReview> decideEvent(String id, {required bool approve, String? reason});

  /// The same endpoint with CANCELLED: the website's "emergency suspension"
  /// of a published event.
  Future<void> cancelEvent(String eventId, {required String reason});

  Future<List<KycReview>> kycQueue();
  Future<KycReview> kycReview(String vendorId);

  /// `PATCH /admin/companies/:id/kyc` -> VERIFIED, REJECTED or
  /// REVISION_REQUESTED (the last two need a reason).
  Future<KycReview> decideKyc(String vendorId, {required KycStatus status, String? reason});

  // ── Governance (UR-20) ──

  /// `GET /admin/users`, filtered by name / email / company and role.
  Future<List<AdminUser>> users({String? query, UserRole? role, AccountStatus? status});

  /// GAP `POST /admin/users`: the website's "Add New User" (any role, active
  /// or suspended at the start). The server e-mails the person a link to set
  /// a password.
  Future<AdminUser> createUser(NewUser user);

  /// `PATCH /admin/users/:id/status` -> SUSPENDED with a reason: the user can
  /// no longer sign in. Super Admin accounts cannot be suspended (403).
  Future<AdminUser> suspendUser(String userId, {required String reason});
  Future<AdminUser> reactivateUser(String userId);

  /// The website's Disputes (AD09): open first, newest first within each.
  Future<List<Dispute>> disputes();
  Future<Dispute> dispute(String id);

  /// Open -> In Progress -> Resolved; [note] goes on the timeline (and is the
  /// resolution note when resolving).
  Future<Dispute> updateDispute(String id, {required DisputeStatus status, String? note});

  // ── Platform (AD08, AD10, AD11, AD12) ──

  /// `GET /admin/categories`: event and service categories, with their counts.
  Future<List<PlatformCategory>> categories();

  /// `POST /admin/categories`.
  Future<PlatformCategory> addCategory(PlatformCategory category);

  /// `PATCH /admin/categories/:id` with `{ active }`.
  Future<PlatformCategory> setCategoryActive(String id, bool active);

  /// GAP `GET /admin/system-health`: telemetry of the services.
  Future<SystemHealth> systemHealth();

  /// GAP `GET /admin/broadcasts`, newest first.
  Future<List<Broadcast>> broadcasts();

  /// GAP `POST /admin/broadcasts`: the server counts the recipients and
  /// sends the notification through the chosen channels.
  Future<Broadcast> sendBroadcast(BroadcastDraft draft);

  /// GAP `GET /admin/settings`.
  Future<PlatformSettings> settings();

  /// GAP `PATCH /admin/settings`.
  Future<PlatformSettings> saveSettings(PlatformSettings settings);
}

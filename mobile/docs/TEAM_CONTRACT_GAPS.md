# Gaps in the team contract

For the team's backend developer. The mobile app follows the team repository
[`mmed555/event-smart`](https://github.com/mmed555/event-smart) (reference commit `f7a5e58`, 27 Nov 2026):
`assets/phase1-analysis/phase1.md` §3–§4, `docs/ARCHITECTURE.md`, and the website in `frontend/src/`.
This file lists what the app needs and those sources do not define yet. For each item it says what the
app sends and expects now, so the server can match it or tell us what to change.

Everything here is implemented in `lib/data/http_repositories.dart` (paths marked `GAP`) and read by the
models in `lib/models/`. When the backend decides otherwise, only those two places change.

> **December 2026: the backend exists.** [`profKarim22/event-smart-backend`](https://github.com/profKarim22/event-smart-backend)
> (reference commit `83f2185`) and its `docs/openapi.json` are now the first source for the API
> (see `docs/TEAM_ALIGNMENT.md`). `lib/data/http_repositories.dart` follows that file path by path and
> field by field. The next section lists what the app needs and the backend does not have. The older
> sections below it are kept as history: many of their items are now settled by `openapi.json`.

## Missing in backend

What the app has, in Mock mode, and the backend (`83f2185`) does not. In the Live build the app
does one of two things, marked in `lib/data/http_repositories.dart`:

- **MOCK**: data that only the app uses and that no other screen or user depends on keeps working
  on the Mock repository (the setting is saved on the phone, not on the server). Used where an error
  would block a whole screen for no benefit.
- **MISSING**: an action on server data (users, events, categories, reviews) that no endpoint
  performs throws `NotInBackend`, and the screen shows "Not available on the server yet". Faking it
  locally would show a change that other users never see.

Fields the app collects but the backend has no column for are not sent (the bodies are Zod
`.strict()`, so an unknown field is a 400), and are listed here.

| Area | What the app needs | Live build now |
|---|---|---|
| Auth | `POST /auth/resend-verification` | MISSING |
| Auth | Verification and reset by 6-digit code (the app's design) | The backend e-mails a 64-character token; the Live build shows one token field instead of six boxes |
| Auth | `organizationName` / `companyName` at register | Not sent; set later in Account (`PATCH /users/me`) |
| Account | Profile photo (`avatarPath` and an upload endpoint) | MISSING |
| Account | `jobTitle`, `company`, `country` on the profile | Not sent |
| Vendor profile | Tagline, bio, logo, cover photo, website, availability | Not sent; name, location and phone are saved |
| Vendor | Payout settings (bank, IBAN, wallet) | MOCK |
| KYC | Commercial register and tax numbers as fields (only the two files are uploaded) | Not sent |
| Services | `titleAr`, pricing model, max price, features, image, turnaround; a service the vendor names freely | Not sent; the service must be one of `GET /services`, matched by name or category (`BackendCatalog.serviceId`) |
| RFQ | Invited vendors and line items | Line items are appended to `requirementsText`; the RFQ is open to every vendor offering the service |
| Quotation | `validUntil`, deposit | Not sent |
| Service orders | Cancel reason; `companyId` on orders and quotations (needed to review the vendor) | Reason not sent; the company is looked up by name |
| Check-in | A typed ticket code, and checking the ticket belongs to the event being scanned (`eventId` is not accepted) | Only `{ token }` is sent; the server checks the token |
| Organizer | Per-ticket attendee list with holder names | Read from `GET /organizer/events/:id/bookings` (one row per booking) |
| Booking | Holder names per ticket at payment | Not sent; tickets carry the account's name |
| Waiting list | Per ticket type, and the user's position | Joined per event; position not shown |
| Events | Editing after approval (the app allows limited edits in APPROVED / PUBLISHED, as the book's lifecycle says) | The backend allows `PATCH` in DRAFT and REJECTED only and answers 409 otherwise |
| Events | Agenda items with a speaker name, and a title per day when there are sessions | Schedules carry `title` and `locationRoom` only; one schedule per session |
| Events | Ticket perks | Not sent |
| Events | Creating a venue (the wizard's free-text venue) | The venue must already exist (`GET /venues`); an unknown one is refused with the list of known venues |
| Admin | Suspending or cancelling someone else's event (`POST /events/:id/cancel` is the owner's only) | MISSING |
| Admin | `POST /admin/users` (create an account) | MISSING |
| Admin | `GET /admin/companies/:id`, `GET /admin/events/:id` | Read from the queues and `GET /events/:id` |
| Admin | Category active flag, Arabic name, color | MISSING (active flag); others not sent |
| Admin | System health telemetry | MOCK (the analytics `health` block is too small for the screen) |
| Admin | Broadcast history, priority and channels | MOCK for the history; the broadcast itself is sent (`POST /admin/notifications/broadcast`) |
| Admin | Platform settings | MOCK |
| Reviews | Organizer or vendor reply to a review (a `reviews.reply` permission exists, no endpoint) | MISSING |
| AI | `currentSlots` and language in `POST /ai/chat` | Not sent (`{ message, sessionId }` only) |
| AI | Free-form logistics plan without an event (`/ai/logistics` needs an `eventId`) | MOCK |
| Marketplace | AI ranking of vendors in the organizer's marketplace list | Not shown; `GET /companies` order |
| Socket.IO | Event names: `openapi.json` says `join:event` / `attendance:update`, the code emits `join_event` / `attendance_update` | The app follows the code; please fix one of the two |

## General conventions the app assumes

| Topic | What the app does | Why |
|---|---|---|
| Field names | Sends the schema's columns in camelCase (`totalAmount`, `availableQuantity`, `requirementsText`, `isRead`), as Prisma returns them. Reads those first, then the web's names (`cat`, `left`, `img`, `tiers`, `remaining`, `match`). | phase1.md §3 names the columns in snake_case only; the API's JSON casing is not stated. |
| States | Sends the schema's values (`PENDING_APPROVAL`, `IN_PROGRESS`, `IN_PERSON`). Also reads the web's spellings (`PendingApproval`, `In Progress`, `In-Person`, `Confirmed`). | The schema and `frontend/src/types` spell them differently. |
| Roles | Sends and reads `attendee`, `organizer`, `vendor`, `admin`. Also reads the uppercase names. | `Role` in `types/index.ts`; `roles.name` in the schema is capitalized. |
| Ids | Treated as strings (`"12"` and `12` both work). | The web uses numeric event ids and string ids elsewhere. |
| Dates | ISO-8601 strings. | The web's mocks use display text (`"Mar 14–15, 2026"`), which an app cannot parse. |
| Errors | Shows `error.message`; uses `error.code` where the flow depends on it (check-in). | phase1.md §4.1. |
| Lists | Reads `data` as an array, or `{ items: [...] }`. `meta` is read for paging. | ARCHITECTURE.md §4. |

## Auth and account

| Endpoint | Request | Response | Why it is listed |
|---|---|---|---|
| `POST /auth/register` | `{ name, email, password, role, organizationName? }` | `{ user, token, refreshToken }` | The body is not defined. `organizationName` fills ORGANIZERS.organization_name or EXECUTION_COMPANIES.company_name. |
| `POST /auth/login` | `{ email, password }` | `{ user, token, refreshToken }` (as `authService.ts`) | There is no refresh endpoint, so the app stores the access token only. A suspended account should answer 403 with `error.code: ACCOUNT_SUSPENDED` and the reason in the message. |
| `POST /auth/forgot-password` | `{ email }` | — | In the contract. The app expects a 6-digit code by email (the website's S05 screen). |
| `POST /auth/verify-email` | `{ email, code }` | — | In the contract; the body is not defined. 400 with `error.code: INVALID_CODE` for a wrong or expired code. |
| `POST /auth/resend-verification` | `{ email }` | — | **Not in the contract.** The website's "Resend code" button has no endpoint; for a password reset the app calls `forgot-password` again. |
| `POST /auth/reset-password` | `{ email, token, password }` | — | In the contract; the body is not defined. The app sends the emailed 6-digit code as `token` (the website goes from the code screen to the new-password screen without checking the code, so the server must check it here). 400 `INVALID_CODE`, 422 for a weak password. |
| `GET /users/me` | — | The user plus its role's row: `organizationName` / `companyName`, `city`, `preferences` (CUSTOMERS.preferences_json), and for vendors `verificationStatus`, `rejectionReason`, `documents`. | The app reads the vendor's KYC status from here (no other endpoint returns it). |
| `PATCH /users/me` | `{ name, organizationName?, preferences? }` | The updated user | A vendor's company name should be refused (409) while KYC is PENDING or VERIFIED. |
| `PATCH /users/me` (profile fields) | `{ name, phone, jobTitle, company, city, country, bio, organizationName?, preferences? }` | The updated user | In the schema: `users.phone` and `customers.city`. **Not in the schema:** `jobTitle`, `company`, `country`, `bio` (the website's profile form has all of them). An empty field is sent as `null` so it clears. |
| `POST /users/me/avatar`, `DELETE /users/me/avatar` | multipart `avatar` (jpg, png or webp) | The updated user with `avatarUrl` | **Not in the contract.** The website's profile has "Change photo" (preset avatars and upload); there is no column or endpoint for a photo. The app uploads the picked file. |
| `GET /users/me/notification-preferences`, `PATCH /users/me/notification-preferences` | `{ emailEnabled, smsEnabled, bookingUpdates, marketingAlerts }` | The same four flags | In the contract (phase1.md §4.2), body not defined: the app uses the schema's NOTIFICATION_PREFERENCES columns (`email_enabled`, `sms_enabled`, `booking_updates`, `marketing_alerts`) in camelCase and also reads snake_case. The website's three switches map to email, SMS and `marketingAlerts` (weekly AI digest); `bookingUpdates` is the schema's fourth flag. The website's `twoFactorEnabled` has no column and is not in the app. |
| `PATCH /users/me/password` | `{ currentPassword, newPassword }` | — | Not in the contract (only forgot / reset). The website's profile has a "change password" form. 403 for a wrong current password, 422 for a weak one. |

## Events

| Endpoint | Request | Response | Why it is listed |
|---|---|---|---|
| `GET /events` | `?q&category&page&limit` | Events with `startsAt`, `endsAt`, `venue` `{ name, city, address }`, `category` `{ name }`, `ticketTypes`, `organizer` `{ id, organizationName }`, `matchScore`, `rating`, `reviewsCount` | The `events` table has no date columns; the app needs the first and last schedule times on every list item. |
| `GET /events?mine=true` | — | The organizer's own events in every status, each with `capacity`, `sold` and the rejection or cancellation reason (`statusReason`) | `GET /events` lists published events only; the contract has no "my events" list (the website reads its local state). |
| `GET /events` filters | `?q&category&city&date` | — | The website's `EventFilterParams`: `city` is a city name; `date` is `weekend` or `month`. Price range, "saved only" and the sort order are applied by the app on the returned list. |
| `GET /users/me/favorites`, `POST` / `DELETE /events/:id/favorite` | — | The saved events (`eventId`) | FAVORITES is in the schema (§3) but has no endpoint. The heart on every event card and the Saved filter need these. |
| `GET /events/recommended` | — | Events with `matchScore` (0..1 or 0..100) | AI-03 has an internal endpoint (`/recommend/hybrid`) but no public one. |
| `GET /events/:id` | — | The event with `schedules`, `speakers`, `sponsors`, `ticketTypes`, and `reviews`, `rating`, `reviewsCount`; for the signed-in attendee `myReview` and `canReview`; for its organizer `checkedInCount` | §4.3 says the details include reviews but not their shape, nor whether this user may review. |
| `POST /events` and `PATCH /events/:id` | `{ title, category, description, format, venue: { name, city, address }, capacity, schedules: [{ title, startAt, endAt }], ticketTypes: [{ id?, name, price, capacity, cancellable }], speakers: [{ name, bio }], sponsors: [{ name }] }` | The event | The contract lists `CRUD /events/:id/schedules`, `/speakers`, `/sponsors` separately; the website's wizard sends everything at once, and so does the app. Category and venue go by name, not by id. `PATCH` must refuse changes the status does not allow (409). |
| `POST /events` and `PATCH /events/:id` (wizard fields) | Adds `coverImage` (link), `capacity` (the venue limit, may be above the sum of the ticket types; below it is 422), `ticketTypes[].perks: string[]`, `agenda: [{ startAt, title, speaker }]` | The event with the same fields (`GET` also reads `coverImagePath`, `imageUrl`, `img`, and `sessions`) | The website's CreateEventWizardView (`img`, `capacity`, `tiers[].perks`, `agenda[]` with a time and a speaker text). EVENTS has `cover_image_path` and `capacity`; TICKET_TYPES has no features column; the contract has no agenda, only `schedules` (the app sends one schedule per day, with the day's start and end). `agenda[].startAt` carries the day and the time; `speaker` is free text, not an id. After approval `capacity` may only go up; the cover, the agenda and the features stay editable. |
| Daily time window | Not sent | — | The website's wizard keeps one text, `time: "09:00 AM – 06:00 PM"`. The app keeps a start and an end for every day (`schedules[]`); the window in the form only fills new days and "Apply to all days". |
| Cover image upload | `coverImage` is a link | — | The website takes a URL only; the app does the same. A file upload endpoint is not in the contract. |
| `POST /events/:id/reviews` | `{ ratingOverall, comment? }` | The review | REVIEWS has `event_id` and the attendee journey ends with "Event Review", but there is no endpoint. 403 unless a ticket of the attendee was USED, 409 if already reviewed. |
| `POST /events/:id/waiting-list` | `{ ticketTypeId }` | `{ position }` | Body and response are not defined. |

## Bookings, tickets and the gate

| Endpoint | Request | Response | Why it is listed |
|---|---|---|---|
| `POST /bookings` | `{ eventId, items: [{ ticketTypeId, quantity }] }` | The PENDING booking with `totalAmount`, its RESERVED tickets and `expiresAt` (end of the seat hold) | The website sends one tier (`{ eventId, tierId, quantity, attendees }`); BOOKING_ITEMS allows several, and the app books several types at once. `expiresAt` has no column. |
| `POST /bookings/:id/pay` | `{ provider: "MOCK", attendees: [{ name }] }` | The CONFIRMED booking with its tickets (or `{ booking, tickets }`, as `ticketsService.ts`) | The holder names are typed during checkout, after the seats are held; the website sends them with `POST /bookings`. |
| `GET /tickets/me` | — | Tickets as `DigitalTicket` (`bookingId`, `eventId`, `eventTitle`, `eventDate` ISO, `venue`, `city`, `seat`, `gate`, `tierName`, `status`, `qrToken`, `attendeeName`), plus `bookingStatus`, `bookingTotal`, `price`, `cancellable` | The app groups the wallet by booking. Without `bookingStatus` / `bookingTotal` it derives them from the tickets. There is no "my bookings" list. |
| `POST /bookings/:id/cancel` | — | The cancelled booking | Allowed only when every remaining ticket's type is `cancellable`; the response should carry the refund. |
| `POST /checkins/verify` | `{ token, eventId }` for a scanned QR, `{ ticketCode, eventId }` for a typed code | 200 `{ valid: true, ticket, attendeeName }`; a refusal as an error envelope with `error.code` (`TICKET_ALREADY_USED`, `EXPIRED`, `FORGED`, ...) and `data: { valid: false, reason }` | The contract input is `{ token }`, the website sends `{ qrToken }`. The app follows the contract; manual entry needs `ticketCode`; `eventId` lets the server refuse a ticket of another event. |
| Socket.IO | Emits `join_gate_room` / `leave_gate_room` `{ eventId }`; listens to `attendance_update` | `{ eventId, checkedInCount, totalCapacity }` | The room events come from `socketService.ts`; the contract names only `attendance_update`. The website's payload (`admittedCount`, `attendeeName`, ...) differs from the contract's; the app reads both. The socket is authenticated with `auth: { token }`. |

## Marketplace (RFQs, quotations, service orders)

| Endpoint | Request | Response | Why it is listed |
|---|---|---|---|
| `GET /companies` | `?q&category&eventId` | Verified companies with `companyName`, `category`, `location`, `averageRating`, `totalReviews`, active `services`, and AI-05 `matchScore` for the event | The contract has `GET /companies/:id` only. |
| `GET /companies/:id` | — | The profile with `averageRating`, `totalReviews` and `reviews` | §4.5 lists reviews in the profile without a shape. The vendor reads its own reviews here with its own id. |
| `CRUD /companies/services` | `{ title, category, pricingReference, isAvailable }` | The service | COMPANY_SERVICES points to SERVICES by `service_id`; the website and the app add a service by name and category. |
| `CRUD /companies/services` (service form fields) | `POST` and `PATCH` add `titleAr`, `description`, `pricingModel` (`daily`, `fixed`, `per_unit`, `hourly`, `custom`), `maxPrice`, `turnaroundDays` (>= 1), `features: string[]`, `imageUrl`; `PATCH` takes any subset | The service with the same fields (`GET` also reads the website's `basePrice` and `isActive`) | The website's AddEditServiceModal (`VendorServiceItem`). COMPANY_SERVICES has only `pricing_reference` and `is_available`, so the Arabic title, pricing model, price ceiling, setup days, feature list and image have no columns. The app shows the price with the unit of the model ("35,000 EGP / m²"); `unitLabel` / `unitLabelAr` are no longer sent. `maxPrice` below `pricingReference` and `turnaroundDays` below 1 are 422. |
| Service image | `imageUrl` is a link (a preset of the website's gallery or any https address) | — | The website also reads an image file as a data URL (`handleImageFileUpload`). The app does not upload photos from the phone: the contract has no upload endpoint for service images (only KYC documents). Add one (for example `POST /companies/services/:id/image`, multipart) if uploads are wanted. |
| `POST /companies/kyc` | multipart: `commercialRegister`, `taxCard` (files) | The company's KYC (`status: PENDING`, `documents`) | Field names are not defined. The app keeps the picked files until the vendor submits both. |
| `POST /rfq` | `{ eventId, category, requirementsText, estimatedBudget, deadline, invitedVendorIds }` | The RFQ | SERVICE_REQUESTS has no category, deadline or invited vendors; the website's `OrganizerRFQPayload` has all three (and `items`). |
| `GET /rfq` | — | Organizer: its RFQs. Vendor: the RFQs it was invited to, each with its own `myQuotation` and AI-05 `aiMatchScore` / `matchReasons` | "By role and authorization" is not detailed. Without `myQuotation` the vendor cannot tell "new" from "quoted". |
| `GET /rfq/:id/quotations` | — | Quotations with `companyId`, `companyName`, `proposedPrice`, `items`, `terms`, `duration`, `validUntil`, `status`, `aiMatchScore`, `vendorRating`, `verifiedKyc` | The comparison fields come from `OrganizerQuotationComparison`. |
| `POST /quotations` | `{ rfqId, proposedPrice, items: [{ title, qty, unitPrice }], validUntil, terms }` | The quotation | The schema stores `deliverables_json`; the item shape and `validUntil` are not defined. The server must recompute `proposedPrice` and refuse an unverified company (403). |
| `PATCH /rfq/:id/select-vendor` | `{ quotationId }` | The new service order (or `{ contract, serviceOrder }`) | The body and response are not defined. The other quotations become REJECTED. |
| `GET /service-orders`, `GET /service-orders/:id` | — | Orders with `orderNumber`, `status`, `totalAmount`, `items`, `terms`, `eventId`/`eventTitle`/`eventDate`, `vendorId`/`companyName`, `organizerName`, `history: [{ status, at, note }]`, `review`, and the website's `milestones`, `progressPercent`, `paidAmount` | The schema's SERVICE_ORDERS has only `contract_id`, `order_number`, `status`, `completion_date`. |
| `PATCH /service-orders/:id/status` | `{ status, reason? }` | The order | `reason` (organizer cancellation) has no column. The website's organizer view calls a new order `CONFIRMED` where the schema says `PENDING`; the app reads both as PENDING. |
| `POST /companies/:id/reviews` | `{ serviceOrderId, ratingOverall, comment? }` | The review | Ties the review to the order so it can be given once, after COMPLETED. The detailed scores (`qualityScore`, `communicationScore`, `valueScore`) are optional. |
| `GET /vendor/dashboard` | — | `{ newRfqs, acceptedQuotes, rating, activeOrders, totalEarnings }` | Fields not defined. |
| Service categories | — | — | Organizers see `Sound & Audio`, `Stage & Lighting`, `Visual & LED Screens`, ... (MarketplaceView, RFQs, AI planner), while the admin taxonomy (`INITIAL_ADMIN_CATEGORIES`) says `Sound & Audio Engineering`, `Lighting & Stage Trussing`, ... One list from `GET /categories` should settle it; the app uses the marketplace names. |

## Super Admin

| Endpoint | Request | Response | Why it is listed |
|---|---|---|---|
| `GET /admin/analytics` | — | `{ totalUsers, totalEvents, totalBookings, verifiedVendors, revenue, pendingEvents, pendingKyc, openDisputes }` | The website's overview cards; the fields are not defined. |
| `GET /admin/events`, `GET /admin/events/:id` | — | Submissions (pending, approved, rejected) with organizer name and email, dates, capacity, counts of ticket types and speakers, `submittedAt`, `rejectionReason` | Only the decision endpoint is in the contract. |
| `POST /admin/events/:id/review` | `{ decision: "APPROVED" \| "REJECTED" \| "CANCELLED", reason? }` | The submission | The body is not defined. `CANCELLED` is the website's "emergency suspension" of a published event (EventModerationView); it cancels the tickets and active service orders and notifies holders and vendors. |
| `GET /admin/companies`, `GET /admin/companies/:id` | — | The KYC queue with contact person, email, phone, `submittedAt`, register / tax numbers and the two documents (`fileUrl`, `fileSize`) | Only the decision endpoint is in the contract. |
| `PATCH /admin/companies/:id/kyc` | `{ status: "VERIFIED" \| "REJECTED" \| "REVISION_REQUESTED", reason? }` | The company's KYC | The body is not defined; `reason` fills `rejection_reason`. |
| `GET /admin/users` | `?q&role` | Users with `status`, `createdAt`, `lastLogin`, `organizationName`, `suspendReason` | `last_login` and the suspension reason have no columns. |
| `PATCH /admin/users/:id/status` | `{ status: "SUSPENDED" \| "ACTIVE", reason? }` | The user | Body not defined. An admin account should not be suspendable (403). |
| `GET /admin/disputes`, `GET /admin/disputes/:id`, `PATCH /admin/disputes/:id` | `PATCH { status: "IN_PROGRESS" \| "RESOLVED", note? }` | `AdminDisputeItem`: `{ id, title, type, status, priority, complainant, respondent, createdAt, updatedAt, description, resolutionNotes, timeline }` | The website has a Disputes screen (AD09) but the schema has no table and the contract no endpoint. Resolving needs a note. How a dispute is opened (by whom, from which screen) is not defined anywhere. |
| `GET /admin/analytics` (phase 6 fields) | — | Besides the totals above: `usersGrowth`, `eventsGrowth`, `bookingsGrowth`, `kycCoverage`, `gateVerifySeconds`; ticketing `audienceUsers`, `issuedTickets`, `attendanceRate`, `avgTicketPrice`, `refundedTickets`, `refundedPercent`; organizers `verifiedOrganizers`, `publishedEvents`, `completedEvents`; vendors `activeRfqs`, `quotesSubmitted`, `contractsAwarded`, `avgResponseHours`; AI and gate `aiSuggestions`, `slotExtractionRate`, `scansToday`, `replaysBlocked`; `growth: [{ month, users, bookings }]`, `categories: [{ name, nameAr, count, percent }]`; `latestPendingEvent`, `latestPendingKyc`, `latestOpenDispute` (titles) | The website's Platform Overview prints all of these (most are constants in `OverviewView.tsx`); the mock sends every one so no card shows a dash. A field the server leaves out reads as 0. |
| `GET /admin/users` (phase 6 fields) | `?q&role&status` | Adds `nameAr`, `eventsCount` / `bookingsCount` / `rfqsCount`, `volumeEgp` (the website's `spentOrEarned` string, `EGP 420,000`, is also read), `auditLog: [{ id, action, actionAr, timestamp, ipAddress?, details, detailsAr, actor }]` | The website's user dossier (UserDetailsModal). `q` also matches the phone; `status` is `ACTIVE` or `SUSPENDED`. The schema has no audit table. |
| `POST /admin/users` | `{ role, name, nameAr?, email, phone?, status: "ACTIVE" \| "SUSPENDED" }` | The user (as `GET /admin/users`) | The website's "Add New User" (AddUserModal). Not in the contract; any role, a duplicate e-mail is 409. The server should e-mail a link to set a password. |
| `GET /admin/companies/:id` (phase 6 fields) | — | Adds `establishedYear`, `reviewedAt`, and per document `issueDate`, `expiryDate` | The website's KYC reviewer prints them (KycReviewerView). |
| `GET /admin/events/:id` (phase 6 fields) | — | Adds `ticketTypes: [{ name, price, capacity }]`, `agenda: [{ time, title }]`, `complianceCheck: { venueConfirmed, pricingValid, termsAccepted, aiContentClean }` | The review screen's tier audit, agenda and "AI Safety & Policy Scan". |
| `GET /admin/categories`, `POST /admin/categories`, `PATCH /admin/categories/:id` | `POST { name, nameAr, type: "event" \| "service", slug, iconName, color, active }`, `PATCH { active }` | `{ id, name, nameAr, type, slug, iconName, color, count, active }` | The contract has `CRUD /admin/categories`; the fields come from the website's `AdminCategoryItem` (the schema has `name`, `slug`, `icon` only). `count` is the number of linked events or vendors. A disabled category must stay out of `GET /categories`. |
| `GET /admin/system-health` | — | `{ apiLatencyMs, apiSuccessRate, aiLatencyMs, aiUptimePercent, aiExtractionAccuracy, gateCheckinAvgMs, gateThroughputPerMin, activeGateSockets, totalCheckinsToday, dbPoolUsagePercent, memoryUsagePercent, redisHitPercent, redisRetrievalMs, cpuLoadPercent, kycVaultPercent, dbConnections, dbMaxConnections, replaysRejected, avgTokensPerQuery, gateSlaSeconds, services: [{ name, nameAr, endpoint, tech, latency, status, badge }], events: [{ id, time, type, title, titleAr, status, latency, detail, detailAr }] }` | The contract says `/admin/analytics` also carries "health and activity" without fields. The website's System Health tab is hard-coded around `AdminSystemHealthMetrics`. `status` is `HEALTHY`, `READY`, `SECURE` or anything else for a problem. |
| `GET /admin/broadcasts`, `POST /admin/broadcasts` | `POST { title, titleAr, body, bodyAr, targetRole: "all" \| "attendee" \| "organizer" \| "vendor", priority: "normal" \| "urgent" \| "critical", channels: ["in_app", "email", "push"] }` | `{ id, title, titleAr, body, bodyAr, targetRole, priority, sentAt, sentBy, recipientsCount, channels }` | User story US-S07 and screen AD11 exist; no endpoint or table. The server counts the recipients (the app only shows an estimate before sending: 8,240 all, 8,008 attendees, 184 organizers, 48 vendors on the website) and creates the notifications. |
| `GET /admin/settings`, `PATCH /admin/settings` | The website's `AdminSystemSettings`: `mockPaymentEnabled`, `sandboxGatewayLatencyMs`, `maintenanceMode`, `allowNewVendorRegistrations`, `requireKYCForRFQs`, `defaultCommissionPercent` (1-10), `ticketRefundGraceHours` (12-120), `aiAutoFlagSuspiciousContent`, `maxUploadFileSizeMb`, `aiProvider`, `aiModelName`, `aiTemperature` (0-1), `aiMaxTokens`, `aiRecommendationEngineEnabled`, `aiIntentExtractionEnabled`, `aiEquipmentPredictorEnabled`, `aiVendorMatchingEnabled`, `aiConfidenceThreshold`, `aiRateLimitPerMin` | The same, plus read-only `aiApiKeyMasked` | AD12 has no table or endpoint. The AI key is never sent to the app; the server only returns it masked. `maxUploadFileSizeMb` and the rate limit are shown by the website but not editable there, so the app sends them back unchanged. |

## Notifications

| Endpoint | Request | Response | Why it is listed |
|---|---|---|---|
| `GET /notifications` | — | `{ items: [{ id, type, title, message, actionUrl, isRead, createdAt, data }], unread }` | The schema has NOTIFICATIONS but the contract only has `/users/me/notification-preferences`. `data` (ids and values such as `eventId`, `eventTitle`, `orderCode`) lets the app write the text in the user's language and open the right screen. |
| `PATCH /notifications/:id` | `{ isRead: true }` | — | Not in the contract. |
| `PATCH /notifications/read-all` | — | — | Not in the contract. |
| Socket.IO `notification` | — | One notification, same shape | The server should put each signed-in socket in the user's own room. |

`type` values the app knows: `BOOKING_CONFIRMED`, `EVENT_REMINDER`, `AI_MATCH`, `WAITLIST_PROMOTED`,
`EVENT_CANCELLED`, `EVENT_APPROVED`, `EVENT_REJECTED`, `QUOTE_RECEIVED`, `SERVICE_ORDER_UPDATED`,
`RFQ_RECEIVED`, `QUOTE_ACCEPTED`, `QUOTE_LOST`, `SERVICE_ORDER_CREATED`, `KYC_VERIFIED`, `KYC_REJECTED`,
`REVIEW_RECEIVED`, `EVENT_SUBMITTED`, `KYC_SUBMITTED`. Others fall back to the server's `title` / `message`.

## AI

| Endpoint | Request | Response | Why it is listed |
|---|---|---|---|
| `POST /ai/chat` | `{ message, language, currentSlots: { category, city, dateRange, budgetMax, format } }` | `{ reply, extractedSlots, suggestedEventIds }` (or `events`) | Used by the website (`aiService.ts`) but not listed in phase1.md §4. The app also handles organizer, vendor and admin questions through the same endpoint; the server knows the role from the JWT. |

## Phase 3: public and attendee screens

| Topic | What the app does | Why |
|---|---|---|
| Speaker profile | Built from the event's `speakers` (`GET /events/:id`): `name`, `role`, `company`, `bio`, `avatar`, `twitterUrl`, `website`, `email`, `expertise`, and the speaker's `pastEvents` / `upcomingEvents` (`{ eventId, title, date, role }`). Arabic text in `roleAr`, `companyAr`, `bioAr`. | SPEAKERS has name, bio and photo only. The website's profile page shows the other fields; there is no `GET /speakers/:id`. |
| Followed organizers | Kept on the phone (as the website's local storage). "Top organizers" on the home screen are derived from the listed events (`organizer.organizationName`, average of the events' ratings). | There is no follow table and no endpoint to rank organizers. |
| Help center, Terms and Privacy | Static text in the app (`lib/features/shared/help_content.dart`, `legal_content.dart`), copied from the website, in English and Arabic. Contacts: `support@smart-event.eg`, WhatsApp `+20 100 234 5678`, hotline `19876`. | No endpoint serves them. If the platform team changes the text, the app needs a release, unless it is served by an endpoint later. |
| 403 / 500 / 404 pages | The router shows 404 for an unknown route. 403 is reached at `/forbidden`; a list that fails with a 5xx shows the 500 wording. The website's fake "diagnostic logs" box is not copied. | Pages with no data of their own. |

## Phase 3, second round: wallet, AI assistant, sharing

| Topic | What the app does | Why |
|---|---|---|
| Pay a held booking | "Pay now" in the wallet opens checkout on the existing PENDING booking and calls `POST /bookings/:id/pay`; no new hold is made. The countdown uses `expiresAt`. | The contract has no "resume payment" step; `expiresAt` has no column (see Bookings). |
| Add to calendar | Opens a Google Calendar "new event" link built from the ticket's event (title, start in UTC, venue). No server call. | The website only shows a "added to calendar" message. |
| Download PDF | **Not built.** The website's button only shows a message ("PDF generated"); no server PDF exists. The ticket can be shared as text instead. | Nothing to match. |
| Share event / ticket | Android's share sheet with text only (title, date, place, ticket code). There is **no link to the event** because the team contract has no public event URL (the website is a single-page app without deep links). | When the platform team publishes event pages (or app links), the share text can carry the address. |
| AI assistant filters | "Active filters" shows the slots the server extracted (`currentSlots`: category, city, dateRange, budgetMax, format); removing a chip drops it from the next request. | phase1.md defines the slots; the website shows only three (category, city, budget). |


## Phase 4: organizer screens

| Endpoint / topic | Request | Response / what the app does | Why it is listed |
|---|---|---|---|
| `GET /organizer/attendees` | `?eventId` (optional) | The tickets sold for the organizer's events: `id`, `ticketCode`, `holderName`, `eventId`, `eventTitle`, `ticketTypeName`, `seat`, `status` (`CONFIRMED`, `USED`) | The contract has no attendee list for the organizer. The website reads its local `tickets` (`BookingsListView`, the Command Center's "Attendees & Bookings" tab). Whether a ticket is `USED` is the server's decision at the gate. |
| `POST /logistics/suggest` | `{ eventType, expectedAttendees, budget, city, language }` | `[{ id, category, name, suggestedQty, unit, specs, estimatedCostMin, estimatedCostMax, selected }]` (or `{ items }`) | `phase1.md` §4.7 lists it among the AI service's internal contracts, not as a public path. The app calls it through the backend, like `/ai/chat`. The website scales a fixed list locally (`AiPlannerView`); the server should do the real planning. |
| `POST /rfq` `items` | `items: [{ name, qty, unit, specs }]` | The RFQ with the same `items` | The website's RFQ has line items (`OrganizerRFQPayload.items`); `SERVICE_REQUESTS` has only `requirements_text`. The app sends both: `requirementsText` is the items written one per line. |
| RFQ vendors | The app invites the first three vendors of `GET /companies?category&eventId` (the AI-05 ranking). | — | The website's "Create RFQ" invites three fixed vendors. Better: the server picks them from `POST /rfq/match` when `invitedVendorIds` is empty. |
| `GET /events?mine=true` `revenue` | — | `revenue` per event (EGP, confirmed sales) | The website shows "Total Revenue" and "Gross Sales" (`event_analytics.revenue` in the schema). Without it the app shows "—" instead of calculating money itself. The demo backend sends seats sold × ticket price, as the website does. |
| Command Center edits | `PATCH /events/:id` with the whole wizard body (ticket types, schedules, speakers, sponsors) | The event | The contract also lists `CRUD /events/:id/schedules`, `/speakers`, `/sponsors`; the app reuses the one PATCH the wizard already uses. Speakers have only `name` and `bio`, sponsors only `name`: no photo, role, tier or logo, because the wizard does not collect them. |
| Organizer settings | `PATCH /users/me` `{ name, organizationName, phone }` | The user | The website also edits the e-mail; the app does not (the e-mail is the sign-in identity). The "gate secret salt" card is text only: the website shows a fixed `HMAC-SHA256 · ACTIVE` and no endpoint rotates it. |
| My Events category filter | Chips built from the `category` of each item of `GET /events?mine=true` (name, as `cat` on the website). | The list items must carry the category name; without it the chips do not show. |

## Phase 5: vendor screens

| Endpoint / topic | Request | Response / what the app does | Why it is listed |
|---|---|---|---|
| `GET /vendor/dashboard` (more fields) | — | `{ newRfqs, acceptedQuotes, pendingQuotes, totalQuotes, pipelineValue, winRatePercent, activeOrders, deliveredProjects, totalEarnings, onTimeRate, responseRate, rating, reviewsCount }` | The overview shows win rate ("75% win rate"), delivered projects, on-time rate and "Total Pipeline"; the website hard-codes them. Without these fields the app shows 0, never a made-up number. |
| `GET /companies/:id` (own profile) | — | The profile with `name`, `nameAr`, `tagline`, `taglineAr`, `bio`, `bioAr`, `logo`, `coverImage`, `categories`, `categoriesAr`, `cities`, `address`, `addressAr`, `phone`, `email`, `website`, `establishedYear`, `crNumber`, `taxNumber`, `kycSubmittedAt`, `kycReviewedAt`, `averageRating`, `totalReviews`, `completedOrdersCount`, `activeOrdersCount`, `totalEarnings`, `responseRatePercent`, `onTimeDeliveryRate`, `isAvailable`, `gallery: [{ id, title, titleAr, imageUrl, category }]` | §4.5 lists services, past work and reviews in the public profile; the field names come from the website's `VendorCompanyProfile`. The Arabic twins are the website's (`nameAr`, `bioAr`, ...); `execution_companies` has one language only. |
| `PATCH /companies/profile` | `{ name, nameAr, tagline, taglineAr, bio, bioAr, phone, email, website, address, addressAr, logo, coverImage, isAvailable }` | The updated profile | **Not in the contract.** The website edits all of these (`updateVendorProfile`). Photos are sent as links: the website also uploads a file as a data URL, which the app does not do (no upload endpoint for company images, and no gallery editing on the website either). |
| `GET /companies/payout-settings`, `PATCH /companies/payout-settings` | `{ bankName, accountHolderName, iban, swiftCode, instapayHandle, vodafoneCash, payoutSchedule: weekly \| biweekly \| monthly, notifyRfqs, notifyQuotes, notifyReviews }` | The same object | **Not in the contract; no column in the schema.** The settings tab of the website keeps them. The IBAN is sensitive: the server should return it only to its owner and may mask it. The three alert switches are the website's local state; here they are saved with the rest. |
| `POST /quotations` (more fields) | `scopeOfWork`, `duration` (days), `depositPercent` (30, 40 or 50) | The quotation with the same fields | The website's form has a scope summary, an advance and a timeline. The schema has `scope_of_work` and `duration`; `depositPercent` has no column. |
| `DELETE /quotations/:id` | — | — | **Not in the contract.** The website's "Withdraw" on My Quotations. Allowed only while the quotation is `PENDING` (409 otherwise). |
| Quotation `feedbackFromOrganizer` | — | `feedbackFromOrganizer` on the quotation | The organizer's note shown on My Quotations when a quote is awarded or declined. No column. |
| `POST /companies/kyc` (numbers) | multipart adds `commercialRegisterNumber`, `taxCardNumber` | The company's KYC with `docNumber` per document | The website's onboarding gate asks for the two numbers next to the files. |
| `GET /rfq` (vendor) contact | — | `organizer: { name, email, phone }` or `organizerEmail`, `organizerPhone` on each RFQ | The RFQ details of the website show how to reach the organizer. |
| `POST /reviews/:id/reply` | `{ text }` | The review with `vendorReply` | **Not in the contract.** The website's "Reply to review" (`replyToVendorReview`). One reply per review; 409 if it already has one; 403 for another vendor's review. |
| `GET /companies/:id` `scores` | — | `scores: { quality, punctuality, communication, value }` (averages, 0..5) | The four bars on the website's reviews tab. `reviews` has `quality_score`, `communication_score`, `value_score` only: `punctuality` has no column. Without `scores` the app averages the reviews it received. |
| Onboarding gate | — | — | The app shows the gate (KYC form, or "under review") on every vendor screen except KYC, the account and the AI assistant while `verificationStatus` is not `VERIFIED`, as the website does. The server must refuse the same calls (403) regardless. The website's "simulate approval" buttons are prototype helpers and are not in the app: the Super Admin approves from the KYC queue (in mock mode too). |


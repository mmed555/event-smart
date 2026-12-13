> **Superseded (December 2026).** The team repository `mmed555/event-smart` is now the base of the
> project and its API contract replaces this file. See `docs/TEAM_ALIGNMENT.md`. Kept as history only.

# API contract expected by the mobile app

> هذا الملف لفريق الخادم (Node.js/Express). التطبيق مبني على هذه المسارات بالضبط؛ أي تغيير يُتفق عليه أولًا ثم يُعدَّل هنا وفي `lib/data/http_repositories.dart`.

Base URL: `API_BASE_URL` (e.g. `http://10.0.2.2:4000/api` from the Android emulator).
Every request after login sends `Authorization: Bearer <JWT>`. A `401` signs the user out.
Responses may be the object itself or wrapped as `{ "data": ... }` — both are accepted.
Errors: any non-2xx with `{ "message": "..." }`; the message is shown to the user.
Money is whole EGP. Dates are ISO-8601 strings.

## Auth

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/auth/login` | `{ email, password }` | `{ token, user: { id, name, email, role, organizationName?, kycStatus? } }` |
| POST | `/auth/forgot-password` | `{ email }` | `204` |

`role` ∈ `ATTENDEE`, `ORGANIZER`, `VENDOR`, `SUPER_ADMIN`. **The role comes from the server only** — the app never sends it on login. The server must also check the role on every protected route.

## Events (attendee)

| Method | Path | Returns |
|---|---|---|
| GET | `/events?q=&category=` | `Event[]` (published only) |
| GET | `/events/recommended` | `Event[]` with `matchScore` 0..1, ranked by the AI service |
| GET | `/events/:id` | `Event` |
| POST | `/events/:id/waitlist` `{ ticketTypeId }` | `{ position }` |

```json
Event = {
  "id": "tcs", "title": "Tech Summit Cairo 2026", "organizerName": "TechEvents Egypt",
  "category": "Technology", "city": "Cairo", "venue": "CICC",
  "startsAt": "2026-03-14T09:00:00Z", "endsAt": "2026-03-15T18:00:00Z",
  "format": "IN_PERSON | ONLINE | HYBRID", "description": "...", "imageUrl": "https://...",
  "matchScore": 0.81,
  "ticketTypes": [ { "id": "tcs-vip", "name": "VIP Pass", "price": 350, "remaining": 8,
                     "cancellable": true, "waitlistEnabled": true } ]
}
```

## Bookings & tickets

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/bookings` | `{ eventId, items: [{ ticketTypeId, quantity }] }` | `Booking` with `status: PENDING`, `expiresAt`, one `RESERVED` ticket per seat |
| POST | `/bookings/:id/pay` | `{ method: "SIMULATED", holders: ["Name", ...] }` | `Booking` with `status: CONFIRMED`, tickets `CONFIRMED` with `qrToken` |
| GET | `/bookings/me` | — | `Booking[]` |
| POST | `/tickets/:id/cancel` | — | `204` (only if the ticket type is cancellable and status is CONFIRMED) |

Rules the server must enforce (the app relies on them):
- **Totals are calculated by the server**, never trusted from the phone.
- Seats are held while `PENDING`; after `expiresAt` the booking is released (`410` on pay).
- Max 6 tickets per booking; `409` if a type no longer has enough seats.

```json
Booking = {
  "id": "b1942", "code": "BK-2026-01942", "status": "PENDING | CONFIRMED | CANCELLED | COMPLETED",
  "total": 650, "expiresAt": "2026-03-01T10:10:00Z",
  "event": { "id": "tcs", "title": "...", "startsAt": "...", "venue": "CICC", "city": "Cairo" },
  "tickets": [ { "id": "t742", "code": "EVQ-2026-TCS-00742", "holderName": "Ahmed Hassan",
                 "ticketTypeName": "VIP Pass", "price": 350, "cancellable": true,
                 "status": "RESERVED | CONFIRMED | USED | CANCELLED",
                 "qrToken": "<signed token>" } ]
}
```

### QR token
`qrToken` must be **signed by the server** (e.g. a JWT or HMAC over `ticketId + eventId`). The app shows it as-is, caches it for offline display, and never validates it itself. A plain ticket ID in the QR would let anyone forge tickets.

## Organizer & gate check-in

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/organizer/events` | — | `[{ id, title, city, startsAt, status, sold, capacity }]` |
| POST | `/checkins` | `{ eventId, qrToken? , ticketCode? }` | `{ result: "SUCCESS" \| "DUPLICATE" \| "INVALID", ticket?: { code, holderName, ticketTypeName } }` |
| GET | `/events/:id/attendance` | — | `{ checkedIn, capacity }` |

`/checkins` must verify the signature, check the ticket belongs to `eventId`, and switch `CONFIRMED → USED` **in one database transaction** so two gates cannot admit the same ticket.

`status` ∈ `DRAFT, PENDING_APPROVAL, APPROVED, REJECTED, PUBLISHED, ACTIVE, COMPLETED, CANCELLED` (Event Lifecycle State Diagram). Scanning is allowed for `PUBLISHED` and `ACTIVE`.

### Socket.IO (server root, not `/api`)
- Connect with `auth: { token }`.
- Client emits `join_event` `{ eventId }` → server adds the socket to room `event:<id>` after checking it is the organizer's event.
- After every successful check-in the server emits `attendance_update` `{ eventId, checkedIn, capacity }` to that room.

## AI assistant

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/ai/chat` | `{ message, history: [{ role, content }] }` | `{ reply, slots: { domain?, city?, budget?, date?, format? }, events: Event[] }` |

Node forwards to the FastAPI service, then **re-validates** the returned events (published, in the DB) before sending them to the app.

## Organizer — event lifecycle

| Method | Path | Effect |
|---|---|---|
| POST | `/organizer/events/:id/submit` | `DRAFT`/`REJECTED` → `PENDING_APPROVAL` (enters the Super Admin queue) |
| POST | `/organizer/events/:id/publish` | `APPROVED` → `PUBLISHED` (visible to attendees) |

## Vendor (execution company)

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/vendor/stats` | — | `{ newRfqs, acceptedQuotes, rating }` |
| GET | `/vendor/kyc` | — | `Kyc` |
| POST | `/vendor/kyc/documents` | multipart: `type` (`COMMERCIAL_REGISTER` \| `TAX_CARD`), `file` (PDF/JPG/PNG ≤ 5 MB) | `Kyc` |
| POST | `/vendor/kyc/submit` | — | `Kyc` with `status: PENDING` (both documents required) |
| GET | `/vendor/rfqs` | — | `Rfq[]` relevant to this vendor's service category |
| GET | `/vendor/rfqs/:id` | — | `Rfq` |
| POST | `/vendor/rfqs/:id/quotes` | `{ items: [{ name, quantity, price }], validUntil, notes }` | `Rfq` with `status: QUOTED` and `quote` |
| POST | `/vendor/rfqs/:id/decline` | — | `Rfq` with `status: DECLINED` |

```json
Kyc = { "status": "UNVERIFIED | PENDING | VERIFIED | REJECTED", "rejectionReason": null,
        "documents": [ { "type": "COMMERCIAL_REGISTER", "fileName": "cr.pdf", "sizeBytes": 1258291,
                         "uploadedAt": "...", "url": "https://.../uploads/kyc/..." } ] }
Rfq = { "id": "r318", "code": "RFQ-2026-0318", "eventTitle": "...", "organizerName": "...", "eventDate": "...",
        "service": "Sound & Audio", "budget": 18000, "requirements": "...",
        "status": "NEW | QUOTED | ACCEPTED | DECLINED | LOST",
        "quote": { "items": [...], "total": 14000, "validUntil": "...", "notes": "..." } }
```

Rules: quotes are refused (`403`) unless the vendor is `VERIFIED`; the quote **total is summed by the server**; documents are locked while `PENDING`/`VERIFIED`; KYC files are served only to their owner and to Super Admins.

## Super Admin

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/admin/overview` | — | `{ pendingEvents, pendingKyc, totalUsers, totalEvents, totalBookings, verifiedVendors }` |
| GET | `/admin/events/reviews` | — | `EventReview[]` (pending and decided) |
| GET | `/admin/events/:id` | — | `EventReview` |
| POST | `/admin/events/:id/approve` | — | `EventReview` (`APPROVED`) |
| POST | `/admin/events/:id/reject` | `{ reason }` **required** | `EventReview` (`REJECTED`, `rejectionReason`) |
| GET | `/admin/kyc` | — | `[{ vendorId, companyName, category, city, kyc: Kyc }]` |
| GET | `/admin/kyc/:vendorId` | — | same item |
| POST | `/admin/kyc/:vendorId/verify` | — | item with `VERIFIED` |
| POST | `/admin/kyc/:vendorId/reject` | `{ reason }` **required** | item with `REJECTED` |

```json
EventReview = { "id": "ffe", "title": "...", "organizerName": "...", "city": "Cairo", "startsAt": "...", "endsAt": "...",
                "description": "...", "ticketTypes": 2, "capacity": 300, "speakers": 0, "organizerVerified": true,
                "status": "PENDING_APPROVAL | APPROVED | REJECTED", "rejectionReason": null }
```
Every `/admin/*` route must check `role == SUPER_ADMIN` on the server.

---

# Additions — November update

## Roles
`role` ∈ `ATTENDEE`, `ORGANIZER`, `VENDOR`, `SUPER_ADMIN` (there is no separate staff role).

- **ORGANIZER** creates and manages events, hires vendors, and scans tickets at the gate of their own events (`POST /checkins` must refuse events that belong to another organizer).

## Registration

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/auth/register` | `{ name, email, password, role, organizationName? }` | same as login: `{ token, user }` |

`role` may be `ATTENDEE`, `ORGANIZER` or `VENDOR`. The server must **reject `SUPER_ADMIN`** here (`403`): admin accounts are created by the platform team. `409` if the email exists. Password: at least 8 characters with one number.

## Sign in with a role card
The sign-in screen shows four cards (Attendee, Organizer, Vendor, Super Admin). The app still calls the same `POST /auth/login` **without** the card; if the role in the response does not match the card, the app shows an error and does not continue. The card never grants a role — the server's role is the only one used.

## Organizer — create event

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/organizer/events` | `EventDraft` + `submit: boolean` | `{ id, title, city, startsAt, status, sold, capacity }` |

`submit: false` → `DRAFT`. `submit: true` → `PENDING_APPROVAL` (needs a schedule and at least one ticket type, else `422`).

```json
EventDraft = {
  "title": "Cairo AI Forum 2026", "category": "Technology", "description": "...",
  "format": "IN_PERSON | ONLINE | HYBRID",
  "venue": "CICC", "city": "Cairo", "address": "El-Nasr Rd, Nasr City",
  "schedule":    [ { "startsAt": "2026-03-14T09:00:00", "endsAt": "2026-03-14T18:00:00", "title": "" } ],
  "ticketTypes": [ { "name": "VIP Pass", "price": 350, "capacity": 100, "cancellable": true } ],
  "speakers":    [ { "name": "...", "bio": "..." } ],
  "sponsors":    [ "Vodafone", "Fawry" ]
}
```

## Organizer — vendors marketplace and quotations

| Method | Path | Body / query | Returns |
|---|---|---|---|
| GET | `/organizer/vendors?q=&category=&eventId=` | — | `VendorListing[]`, **verified vendors with at least one active service only**; with `eventId`, ranked by the AI match and each item has `matchScore` 0..1 |
| POST | `/organizer/rfqs` | `{ vendorId, eventId, service, budget, requirements }` | `Rfq` (`NEW`); `403` if the vendor is not verified |
| GET | `/organizer/quotations` | — | every `Rfq` this organizer sent, each with `vendorId`, `vendorName` and `quote` when one exists |
| POST | `/organizer/quotations/:rfqId/accept` | — | `201` + `ServiceOrder` (`PENDING_ACCEPTANCE`); that RFQ becomes `ACCEPTED`, other open RFQs for the same event + service become `LOST`. See **Service orders** below |

```json
VendorListing = { "id": "u3", "companyName": "SoundWave Pro", "category": "Sound & Audio",
                  "verified": true, "rating": 4.9, "matchScore": 0.98,
                  "services": [ { "id": "s1", "name": "Line Array PA System", "fromPrice": 18000, "active": true } ] }
```
`GET /vendor/rfqs` must return only the RFQs addressed to the signed-in vendor.

## Vendor — services catalog

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/vendor/services` | — | `VendorService[]` (active and hidden) |
| POST | `/vendor/services` | `{ name, fromPrice }` | `VendorService` |
| PATCH | `/vendor/services/:id` | `{ active?, fromPrice? }` | `VendorService` |
| DELETE | `/vendor/services/:id` | — | `204` |

## AI assistant for every role

`POST /ai/chat` is now used by all four roles. The server reads the role from the JWT (never from the request body) and answers within that role's data only:

| Role | Answers with |
|---|---|
| ATTENDEE | `reply`, `slots`, `events` (as before) |
| ORGANIZER | `reply`, optional `vendors: VendorListing[]` (vendor suggestions), ticket-price, description and gate help |
| VENDOR | `reply` (own RFQs, price guidance, KYC status) |
| SUPER_ADMIN | `reply` (approval and KYC queues) |

Response shape: `{ reply, slots?, events?, vendors? }`.

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/ai/extract-bio` | multipart: `speakerName`, `file` (PDF/DOCX ≤ 10 MB) | `{ bio }` — a draft the organizer reviews before submitting |

## Service orders

Accepting a quotation creates a **service order** (the book's `CONTRACTS` table: `id`, `quotation_id` **unique**, `status`).
The vendor moves it forward; the organizer follows it and may cancel it before work starts.

```
PENDING_ACCEPTANCE --vendor accept--> ACCEPTED --vendor start--> IN_PROGRESS --vendor complete--> COMPLETED
PENDING_ACCEPTANCE --vendor decline (reason)--> DECLINED
PENDING_ACCEPTANCE | ACCEPTED --organizer cancel (reason)--> CANCELLED
```

`COMPLETED`, `DECLINED` and `CANCELLED` are final. Any other transition is refused with `409`; a missing reason with `422`.
A decline or cancel leaves the RFQ `ACCEPTED`; the organizer sends a new RFQ to hire someone else.

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/organizer/service-orders` | — | `ServiceOrder[]` for the signed-in organizer's events, newest first |
| GET | `/organizer/service-orders/:id` | — | `ServiceOrder` (`404` if it is not theirs) |
| POST | `/organizer/service-orders/:id/cancel` | `{ reason }` **required** | `ServiceOrder` (`CANCELLED`) |
| GET | `/vendor/service-orders` | — | `ServiceOrder[]` addressed to the signed-in vendor, newest first |
| GET | `/vendor/service-orders/:id` | — | `ServiceOrder` (`404` if it is not theirs) |
| POST | `/vendor/service-orders/:id/accept` | — | `ServiceOrder` (`ACCEPTED`) |
| POST | `/vendor/service-orders/:id/decline` | `{ reason }` **required** | `ServiceOrder` (`DECLINED`) |
| POST | `/vendor/service-orders/:id/start` | — | `ServiceOrder` (`IN_PROGRESS`) |
| POST | `/vendor/service-orders/:id/complete` | — | `ServiceOrder` (`COMPLETED`) |

```json
ServiceOrder = {
  "id": "so14", "code": "SO-2026-0014", "quotationId": "q-r299", "rfqId": "r299", "rfqCode": "RFQ-2026-0299",
  "eventId": "aim", "eventTitle": "AI Builders Meetup #12", "eventDate": "2026-11-20T18:00:00",
  "service": "Sound & Audio", "organizerName": "TechEvents Egypt", "vendorId": "u3", "vendorName": "SoundWave Pro",
  "items": [ { "name": "Compact PA", "quantity": 1, "price": 3200 } ], "total": 4500, "notes": "...",
  "status": "PENDING_ACCEPTANCE | ACCEPTED | IN_PROGRESS | COMPLETED | DECLINED | CANCELLED",
  "createdAt": "2026-11-19T10:00:00",
  "history": [ { "status": "PENDING_ACCEPTANCE", "at": "2026-11-19T10:00:00", "note": null } ]
}
```
- `items` and `total` are copied from the accepted quotation. The **server** computes the total; the app never sums it.
- `history` is oldest first and gets one entry per transition. `note` holds the decline/cancel reason.
- `Rfq` gains optional `eventId`, and `quote` gains optional `id` (the quotation id).
- Only the vendor named on the order may call the `/vendor/...` actions, and only the event's organizer may call `/organizer/...`.

## Reviews

The book's ERD has `REVIEWS(id, customer_id, company_id, event_id, quality_score)`. We use it for two kinds of review:

| Kind | Who rates whom | Allowed when (server decides) | Limit |
|---|---|---|---|
| `EVENT` | an **attendee** rates an **event** | the attendee has a ticket for that event that was checked in (`USED`) | one per attendee per event |
| `VENDOR` | an **organizer** rates the **vendor** of a service order | the service order is `COMPLETED` | one per service order |

A review is `rating` (= `quality_score`, whole stars **1..5**) plus an optional `comment` (≤ 500 characters). It cannot be edited after it is posted.
Vendor reviews make up the vendor's `rating` (shown in `/organizer/vendors`, `/vendor/stats` and the AI vendor match). The **server** computes the average.
Suggested columns beyond the ERD: `kind`, `reviewer_id`, `service_order_id` (unique, for `VENDOR`), `comment`, `created_at`. `event_id` is set for both kinds; `company_id` only for `VENDOR`.

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/events/:id/reviews` | — | `ReviewSummary` for the event; `mine` and `canReview` are about the signed-in attendee |
| POST | `/events/:id/reviews` | `{ rating, comment? }` | `201 Review`. `403` if the caller did not attend (no `USED` ticket) or is not an attendee, `409` if already reviewed, `422` for a rating outside 1..5 or a comment that is too long |
| POST | `/organizer/service-orders/:id/review` | `{ rating, comment? }` | `201 Review`. `409` unless the order is `COMPLETED` and has no review yet, `404` if it is not the caller's order |
| GET | `/organizer/vendors/:id/reviews` | — | `ReviewSummary` of a vendor (`VENDOR` reviews) |
| GET | `/vendor/reviews` | — | `ReviewSummary` of the signed-in vendor |

```json
Review = { "id": "rv7", "kind": "EVENT | VENDOR", "rating": 4, "comment": "...", "reviewerName": "Ahmed Hassan",
           "createdAt": "...", "eventId": "dfc", "eventTitle": "DevFest Cairo 2026",
           "vendorId": null, "serviceOrderId": null }
ReviewSummary = { "average": 4.7, "count": 35, "items": [ Review, ... ],   // newest first; may be only the latest page
                  "mine": null, "canReview": true }                         // event summaries only
```
- `ServiceOrder` gains `review: Review | null`, the organizer's review of the vendor for that order. The organizer sees it as "Your review" and the vendor as "Organizer's review".
- For organizer and vendor reviews, `reviewerName` is the organizer's company name.

## Notifications (UR-19)

The book's ERD has `NOTIFICATIONS(id, user_id, type, message)`. The app also needs `read` and `created_at`. A `data` JSON column holds the ids and values the text and the link use.
The app writes the title and the line of detail **in the user's language** from `type` and `data`. The server's `title` / `message` are used only for types the installed app does not know yet, so new types can ship without an app release.

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/notifications` | — | `{ items: Notification[], unread }`: the signed-in user's notifications, newest first (the latest 50); `unread` counts all of them |
| POST | `/notifications/:id/read` | — | `204` (`404` if not the caller's) |
| POST | `/notifications/read-all` | — | `204` |

**Live:** after the Socket.IO handshake (`auth: { token }`) the server puts the socket in the user's own room and emits `notification` with a `Notification` whenever one is created.

```json
Notification = { "id": "n81", "type": "SERVICE_ORDER_UPDATED", "createdAt": "...", "read": false,
                 "data": { "serviceOrderId": "so14", "orderCode": "SO-2026-0014", "status": "ACCEPTED", "eventTitle": "..." },
                 "title": "Service order accepted", "message": "SO-2026-0014 was accepted by SoundWave Pro" }
```

| `type` | Sent to | When | `data` the app uses |
|---|---|---|---|
| `BOOKING_CONFIRMED` | attendee | payment succeeded | `eventId, eventTitle, bookingId, count` |
| `EVENT_REMINDER` | attendee | before an event they booked | `eventId, eventTitle, startsAt` |
| `AI_MATCH` | attendee | a new event scores high for them | `eventId, eventTitle, matchScore` |
| `WAITLIST_PROMOTED` | attendee | a seat frees up and they are first on the waiting list | `eventId, eventTitle, ticketType` |
| `EVENT_CANCELLED` | ticket holders | the organizer or an admin cancels the event | `eventId, eventTitle, reason` |
| `EVENT_APPROVED` / `EVENT_REJECTED` | organizer | Super Admin decision | `eventId, eventTitle, reason?` |
| `QUOTE_RECEIVED` | organizer | a vendor quotes on their RFQ | `rfqId, vendorName, service, eventTitle, total` |
| `SERVICE_ORDER_UPDATED` | the other side of the order | any status change | `serviceOrderId, orderCode, status, eventTitle, vendorName, organizerName, reason?` |
| `RFQ_RECEIVED` | vendor | an organizer sends them an RFQ | `rfqId, organizerName, service, eventTitle` |
| `QUOTE_ACCEPTED` / `QUOTE_LOST` | vendor | their quote is accepted / another one was | `rfqId, organizerName?, service, eventTitle` |
| `SERVICE_ORDER_CREATED` | vendor | their quote was accepted (order awaits them) | `serviceOrderId, orderCode, rfqId, organizerName, eventTitle` |
| `KYC_VERIFIED` / `KYC_REJECTED` | vendor | Super Admin decision | `reason?` |
| `REVIEW_RECEIVED` | vendor | an organizer rates a completed order | `rating, organizerName, eventTitle, serviceOrderId` |
| `EVENT_SUBMITTED` | every Super Admin | an event enters `PENDING_APPROVAL` | `eventId, eventTitle, organizerName` |
| `KYC_SUBMITTED` | every Super Admin | a vendor submits KYC | `vendorId, vendorName` |

Money in `data.total` is in EGP as a number. Dates are ISO-8601.

### Push notifications (reserved, not used by the app yet)
FCM push will reuse the same `Notification` records. Planned routes (not implemented):

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/devices` | `{ token, platform: "ANDROID" }` | `204` — register the phone's FCM token for the signed-in user |
| DELETE | `/devices/:token` | — | `204` — on sign-out |

The FCM payload should carry `{ notificationId, type, data }` so a tap opens the same screen as the in-app list.

## Organizer — edit, cancel and delete events (UR-12)

Follows the book's **Event Lifecycle State Diagram** (Figure 4.18):

```
DRAFT --submit--> PENDING_APPROVAL --approve--> APPROVED --publish--> PUBLISHED --start time--> ACTIVE --end time--> COMPLETED
                                   --reject---> REJECTED --organizer edits--> DRAFT
PUBLISHED --organizer / admin cancellation--> CANCELLED
ACTIVE    --emergency cancellation----------> CANCELLED
```

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/organizer/events/:id` | — | `EventDraft` with the server's ticket-type ids (`ticketTypes[].id`), for the edit screen |
| PATCH | `/organizer/events/:id` | `EventDraft` + `submit: boolean` | `OrganizerEvent`; `409` when a locked field changed (see below) |
| POST | `/organizer/events/:id/cancel` | `{ reason }` **required** | `OrganizerEvent` with `status: CANCELLED` and `cancelReason` |
| DELETE | `/organizer/events/:id` | — | `204`; only for events that were never published |

**What can be edited after publishing.** The server must refuse other changes with `409`:

| Status | Editable | Locked |
|---|---|---|
| `DRAFT`, `REJECTED` | everything. Saving a `REJECTED` event makes it `DRAFT`; `submit: true` sends it to `PENDING_APPROVAL` | — |
| `APPROVED`, `PUBLISHED` | `description`, `speakers`, `sponsors`; **new** ticket types; **more** seats on an existing type | `title`, `category`, `format`, `venue`, `city`, `address`, `schedule`; an existing type's `name`, `price` and `cancellable`; removing an existing type; lowering a capacity. `submit` is refused. To change these, cancel and create a new event |
| `PENDING_APPROVAL`, `ACTIVE`, `COMPLETED`, `CANCELLED` | nothing (`409`) | everything |

Existing ticket types are matched by `id`. A type without `id` is new. Changes to a published event show up at once in `/events` and `/events/:id`.

**Cancelling** (`PUBLISHED` or `ACTIVE` only; anything else gets `409`, a missing reason gets `422`):
- every booking and every unused ticket of the event becomes `CANCELLED`, and the server refunds them;
- every ticket holder receives `EVENT_CANCELLED` with the reason;
- every open service order for the event becomes `CANCELLED` with the same reason, and its vendor receives `SERVICE_ORDER_UPDATED`;
- the event leaves `/events`.

**Deleting** is for `DRAFT`, `REJECTED` and `APPROVED` events, which were never published so nobody holds a ticket. Otherwise the server returns `409`.

`OrganizerEvent` gains optional `cancelReason`.

## Account (UR-01)

The book's ERD has `USERS(id, email, password, name, role_id, status, created_at)`, `ORGANIZERS(user_id, organization_name)`, `CUSTOMERS(user_id, preferences JSON)` and the execution company's name. There is no phone field.

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | `/me` | — | the signed-in `User` |
| PATCH | `/me` | `{ name, organizationName?, preferences? }` | the updated `User` |
| POST | `/me/password` | `{ currentPassword, newPassword }` | `204`; `403` if `currentPassword` is wrong, `422` if `newPassword` is weak or the same |

`User` = the login `user` object, plus `preferences` for attendees:

```json
{ "id": "u1", "name": "Ahmed Hassan", "email": "...", "role": "ATTENDEE", "organizationName": null,
  "preferences": { "categories": ["Design", "Startup"], "city": "Cairo", "maxBudget": 300, "format": "IN_PERSON" } }
```

Rules:
- `email` and `role` never change through `/me`. The server ignores them.
- `name` needs at least 2 characters (`422`).
- `organizationName` is the organizer's organization or the vendor's company name. It can't be empty for those roles. A **vendor's company name is locked (`409`) while KYC is `PENDING` or `VERIFIED`**, because the Super Admin checks it against the documents. The marketplace shows the new name.
- `preferences` (attendees only; every field optional) feed `/events/recommended`. Events meeting more preferences rank higher, and events whose cheapest ticket is above `maxBudget` rank last.
- `newPassword` follows the registration rule: at least 8 characters with one number.

## Governance (UR-20)

### Users
The book's `USERS.status` is `ACTIVE | SUSPENDED`.

| Method | Path | Body / query | Returns |
|---|---|---|---|
| GET | `/admin/users?q=&role=` | `q` matches name, email or company; `role` ∈ `ATTENDEE, ORGANIZER, VENDOR, SUPER_ADMIN` | `AdminUser[]`, newest first |
| POST | `/admin/users/:id/suspend` | `{ reason }` **required** | `AdminUser` (`SUSPENDED`); `403` for a Super Admin account |
| POST | `/admin/users/:id/reactivate` | — | `AdminUser` (`ACTIVE`) |

```json
AdminUser = { "id": "u24", "name": "Karim Fathy", "email": "...", "role": "ATTENDEE", "organizationName": null,
              "status": "SUSPENDED", "suspendReason": "Resold tickets above face value", "createdAt": "..." }
```
A suspended account:
- **cannot sign in**: `POST /auth/login` returns `403` with a message containing the reason;
- **loses its sessions**: every authenticated call returns `401`, and the app signs out.

### Complaints
The book lists "Reviewing complaints and platform issues" among the Super Admin's duties but has no table for them. Suggested: `COMPLAINTS(id, reporter_id, kind, target_id, target_name, reason, message, status, reply, created_at, closed_at)`.

- Senders: **attendees and organizers** only (`403` for others).
- `kind` ∈ `EVENT | VENDOR | USER | PLATFORM`. `targetId` / `targetName` are required except for `PLATFORM`. `USER` is used to report an event's organizer.
- `reason` ∈ `misleading | noShow | quality | payment | behaviour | safety | other`.
- `message` is at least 10 characters.
- `status`: `OPEN` → `CLOSED`. Closing **requires a written reply** (`422` without one, `409` if already closed).

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/complaints` | `{ kind, targetId?, targetName?, reason, message }` | `201 Complaint`; every Super Admin receives `COMPLAINT_SUBMITTED` |
| GET | `/complaints/me` | — | the caller's complaints, newest first |
| GET | `/admin/complaints` | — | all complaints, open first, then newest first |
| GET | `/admin/complaints/:id` | — | `Complaint` |
| POST | `/admin/complaints/:id/close` | `{ reply }` **required** | `Complaint` (`CLOSED`, `reply`, `closedAt`); the sender receives `COMPLAINT_CLOSED` |

```json
Complaint = { "id": "c4", "kind": "VENDOR", "targetId": "v-echo", "targetName": "Echo Events Audio",
              "reason": "noShow", "message": "...", "reporterId": "u2", "reporterName": "Mona Adel", "reporterRole": "ORGANIZER",
              "status": "OPEN", "createdAt": "...", "reply": null, "closedAt": null }
```

From a complaint the admin can act on what it is about:
- a vendor or user complaint opens that account, where the admin can suspend it;
- an event complaint offers admin cancellation:

| Method | Path | Body | Returns |
|---|---|---|---|
| POST | `/admin/events/:id/cancel` | `{ reason }` **required** | `204`; same effects as the organizer's cancellation (book: "Organizer / Admin cancellation"); `409` unless `PUBLISHED` / `ACTIVE` |

New notification types:

| `type` | Sent to | `data` |
|---|---|---|
| `COMPLAINT_SUBMITTED` | every Super Admin | `complaintId, reporterName, targetName, kind` |
| `COMPLAINT_CLOSED` | the sender | `complaintId, targetName, reply` |

`GET /admin/overview` gains `openComplaints`. `Event` gains optional `organizerId`, used to report the organizer.


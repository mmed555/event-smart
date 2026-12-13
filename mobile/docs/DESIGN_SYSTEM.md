# Design system (phase 2)

The app's look follows the team website (`mmed555/event-smart`, `frontend/tailwind.config.ts`,
`src/components/ui`, `src/components/layout`), adapted to a phone. Dark mode stays as an app extra.
This file is the map for phases 3-6: use these pieces; do not restyle screens one by one.

## Tokens (`lib/core/theme.dart`)

Colors come from `context.colors` (`AppPalette`); never `Colors.*` or a hex in a widget
(`test/theme_test.dart` enforces it).

| Website token | `AppPalette` (light) | Notes |
|---|---|---|
| `brand.primary` #2563EB | `primary`, `primaryFill`, `link` | `primaryDark` #1D4ED8 is blue-700, the active-nav text |
| `brand.ai` #4F46E5 | `ai`, `aiFill`, `aiText` | |
| `status.aiMatchBg` #EEF2FF | `aiSoft` | |
| `brand.canvas` #F8FAFC | `surface` | scaffold background |
| `brand.surface` #FFFFFF | `card`, `field` | cards, app bar, bar, sheets |
| `brand.sidebar` #0F172A | `hero` | dark panels: ticket pass, scanner, snackbar |
| `brand.header` #1E293B | `heroRaised` | |
| `status.success` #10B981 / `successBg` #DCFCE7 | `success` / `successBg` | icons, bars. For **text** use `successText` #047857 (the Badge's green): #10B981 on white is only 2.5:1 |
| `status.pending` #F59E0B / `pendingBg` #FEF3C7 | `warning` / `warningBg` | text: `warningText` #B45309 |
| `status.error` #EF4444 / `errorBg` #FEE2E2 | `dangerBg`; `danger` is #DC2626 | `danger` is the website's danger **button** red, kept for icons and text because #EF4444 is too light; badge text is `dangerText` #B91C1C |
| Button `success` #059669, `danger` #DC2626 | `successFill`, `dangerFill` | |
| slate 900 / 700 / 500 / 200 / 100 | `ink`, `body`, `muted`, `border`, `neutralBg` | |

Radii (`AppRadii`): `sm` 8, `md` 12 (buttons, inputs, menus), `lg` 16 (cards, dialogs), `xl` 24 (sheets),
`pill`. Shadows (`AppShadows.soft/card/elevated`) are the website's three; on dark they are black and stronger.

## Fonts

Plus Jakarta Sans (Latin), IBM Plex Sans Arabic (Arabic), JetBrains Mono (numbers, codes, prices). They are
bundled in `assets/fonts` (SIL OFL, `assets/fonts/OFL.txt`), so the app looks the same offline; there is no
runtime download. English text uses Jakarta first and Plex as fallback; Arabic uses Plex first, as the
website's `html[dir=rtl]` does. Use `AppTheme.mono(...)` for numbers.

> A button's, tab's or snackbar's `textStyle` **replaces** the ambient style instead of merging with it. Build
> such styles from `Theme.of(context).textTheme.xxx.copyWith(...)`, never from a bare `TextStyle(...)`, or the
> text silently falls back to the system font. `test/design_system_test.dart` checks this.

## Shared components (`lib/widgets/common.dart`)

| Website | App | Notes |
|---|---|---|
| `Card` (rounded-2xl, slate-200 border, `shadow-soft`) | `AppCard` | `elevated: true` for the `card` shadow |
| `Badge` (gray, blue, ai, green, amber, red, dark; optional dot) | `StatusChip(label, tone:, dot:)` | `Tone.neutral/info/ai/success/warning/danger/dark` |
| `Button` (primary, ai, outline, ghost, success, danger, link, dark; sm/md/lg; icon; loading) | `AppButton` | md is 48px tall: the phone touch target |
| Inputs (rounded-xl, blue focus) | `InputDecorationTheme` | plain `TextField` / `TextFormField` |
| Filter pills | `ChoiceChip` / `FilterChip` via `chipTheme` | selected = solid blue |
| Modal / drawer | bottom sheet (24px top corners) and dialog (16px) via the theme | |
| Toast | `SnackBar` via the theme (slate-900, floating) | `showError(context, e)` |

`FilledButton`, `OutlinedButton` and `TextButton` are styled by the theme to match `primary`, `outline` and
`link`; existing screens already use them. Use `AppButton` when you need another variant, a size, or loading.

## Navigation (`lib/widgets/nav_config.dart`, `role_shell.dart`)

The website's sidebar tabs become a bottom bar of at most four main tabs plus **More**; every other tab is in
the More sheet under the website's section headings. The active item uses the role's accent, as on the
website's sidebar: admin and attendee blue, organizer indigo, vendor emerald.

| Role | Bar | More |
|---|---|---|
| Attendee | Home, Explore, Tickets, AI | Profile |
| Organizer | Home, Events, Create, Vendors | Command center, Live gate scanner, Attendees & bookings, AI planner, RFQ tenders, Vendor reviews, Settings, Account |
| Vendor | Home, RFQs, Services, Orders | Reviews, KYC, Account |
| Super Admin | Overview, Approvals, KYC, Users | Disputes and Categories (Platform Operations), System health, Broadcast and Settings (Infrastructure & Config), Account |

Organizer, vendor and admin also keep the floating AI button above the bar.

**To add a screen from phases 3-6**, add one `NavDestination` to the role's list in `nav_config.dart`, in the
order of the router:

- a tab of the shell: add its `StatefulShellBranch` to `router.dart` at the same position;
- a full-screen route opened on top of the shell (back button): set `pushed: true`;
- `inBar: true` for one of the main tabs (keep the bar at four plus More), otherwise it goes in More under a
  `sectionKey` (the website's `sectionEn`/`sectionAr`; add the strings to `l10n.dart`).

`RoleShell` asserts that the config and the router agree, and `test/navigation_test.dart` opens every role.
Website tabs that have no screen yet are not listed, so there are no dead links; each phase adds its own. After
phase 4 the organizer has every tab of `OrganizerLayout.tsx`, after phase 5 the vendor has every tab of `VendorLayout.tsx`; after phase 6 the Super Admin has every tab of `AdminLayout.tsx`.

## Public screens (phase 3)

Screens open to everyone, signed in or not (`lib/features/shared/`, `lib/features/auth/`):

| Screen | Route | File |
|---|---|---|
| Forgot password (S03) | `/forgot-password` | `auth/forgot_password_screen.dart` |
| Verify email / 6-digit code (S05) | `/verify-email?email=&purpose=verify\|reset` | `auth/verify_email_screen.dart` |
| Set new password (S04) | `/reset-password?email=&code=` | `auth/reset_password_screen.dart` |
| Help center (S06) | `/help` | `shared/help_center_screen.dart` |
| Terms and Privacy (S10) | `/terms`, `/privacy` | `shared/terms_privacy_screen.dart` |
| 403 / 500 / 404 (S08, S09, S07) | `/forbidden`, `/server-error`, any unknown route | `shared/error_screens.dart` |

- The three recovery screens share `AuthPage` (`auth/auth_widgets.dart`): an icon tile, a `StatusChip` badge, a
  title, the form and a "back to sign in" link. Use it for any new auth step.
- `/help`, `/terms`, `/privacy`, `/forbidden` and `/server-error` are listed in `_publicPaths` in `router.dart`;
  the signed-out redirect leaves them alone. A signed-out visitor who opens an unknown address is sent to
  sign in, a signed-in user sees the 404 page.
- Help and Terms are in the More sheet of every role (section "Support", `pushed: true`), so they are reachable
  from any account.
- Links, e-mail addresses and phone numbers open through `openLink(context, target)` (`lib/core/links.dart`,
  `url_launcher`); when the phone cannot open one, the text is copied and the user is told. The manifest's
  `<queries>` names the `https`, `mailto` and `tel` schemes (Android 11+ needs them).
- The attendee's home, Explore, event details and speaker profile use `EventCard` (`attendee/event_card.dart`) and
  the `Category` icons and colors in `models/catalog.dart`.

## Wallet, AI assistant, profile, sharing (phase 3, second round)

- **Wallet** (`attendee/tickets_screen.dart`): tabs All / Upcoming / Past (Upcoming opens first), a banner for unpaid
  bookings, one card per booking with a thumbnail, the date and code, the ticket count and total, a status chip,
  **Pay now** (pending only) and Show / Hide tickets. Unpaid tickets show as Reserved and have no QR.
- **Ticket pass**: gate and seat when the server sends them, the anti-replay note, **Add to calendar**
  (`core/calendar.dart`) and **Share ticket**.
- **AI assistant**: an indigo header with Clear chat, "Active filters" chips you can remove, a row of quick prompts,
  a "Suggested events" label above the event cards, and a thinking indicator.
- **Profile**: the edit form has the photo (`UserAvatar` in `widgets/common.dart`), phone, bio, and for attendees job
  title, company, city and country. The account screen has the four notification switches, saved at once.
- **Sharing**: `shareText(context, text)` (`core/share.dart`, `share_plus`) opens Android's share sheet. Event details
  have a share button in the app bar; the ticket pass has Share ticket.


## Organizer screens (phase 4)

Every tab of the website's organizer sidebar (`OrganizerLayout.tsx`) has a screen. All are in
`lib/features/organizer/`; all but the shell tabs are `pushed: true` entries in the "More" sheet, under the
website's sections (Operations & Gate, AI & Procurement, Feedback & Settings).

| Website tab | Route | Screen |
|---|---|---|
| Platform Overview | `/o/home` | `organizer_home_screen.dart`: welcome banner, six KPIs, review banner, live gate card, events with sales progress and **Command center**, AI planner card |
| My Events | `/o/events` | `organizer_events_screen.dart`: status tabs with counts, search, **Command center** on every card |
| Create Event Wizard | `/o/create` | `create_event_screen.dart`: five steps as on the website: 1 basics and cover image, 2 venue, daily time window ("Apply to all days"), the multi-day schedule and total capacity, 3 ticket tiers with their features, 4 program (agenda sessions with time, day, title and speaker, then speakers and sponsors), 5 review (every section with Edit, and what must be fixed before sending). "Save draft" stays in the app bar; editing an approved event keeps its locks |
| Event Command Hub | `/o/command?event=<id>` | `command_center_screen.dart`: event switcher, Overview / Ticket tiers / Agenda / Speakers / Sponsors / Attendees. Edits go through `PATCH /events/:id` and follow `editLevelFor` |
| Live Gate QR Scanner | `/o/checkin` -> `/o/scan/:eventId` | `gate_hub_screen.dart` lists the open gates; `scanner_screen.dart` scans |
| Attendees & Bookings | `/o/bookings` | `bookings_screen.dart`: search, state filter, Export CSV (Android share sheet). `AttendeeTile` is reused by the Command Center |
| AI Logistics Planner | `/o/planner` | `ai_planner_screen.dart`: parameters, generated package, tick lines, **Convert to RFQ** |
| B2B Vendor Marketplace, Quotations Matrix, Service Orders | `/o/vendors?tab=` | `vendors_screen.dart`: three tabs (`tab=quotes`, `tab=orders` open the second and third) |
| RFQ Tenders | `/o/rfqs` | `rfq_management_screen.dart`: RFQ cards, **Compare quotations** (opens the Vendors quotations tab), and `showCreateRfqSheet` (also opened by the planner with the ticked lines) |
| Vendor Reviews | `/o/reviews` | `organizer_reviews_screen.dart`: the reviews this organizer gave, from its service orders |
| Settings & Security | `/o/settings` | `organizer_settings_screen.dart`: organization, lead, phone (the e-mail is read-only), gate security card |

Event statuses have labels (`status_<STATUS>` in `l10n.dart`); use them instead of printing the API value.
Rows that mix badges and text use `Wrap`, not `Row`, so a long Arabic label cannot overflow on a 360 dp phone.

## Vendor screens (phase 5)

Every tab of the website's vendor sidebar (`VendorLayout.tsx`) has a screen, in `lib/features/vendor/`. The bar keeps
Home, RFQs, Services and Orders; the rest are `pushed: true` entries in "More", under the website's sections
(Core & Profile, RFQ & Quotations, Execution & Reputation, Governance & Settings).

| Website tab | Route | Screen |
|---|---|---|
| Platform Overview | `/v/home` | `vendor_home_screen.dart`: banner, five KPIs (new RFQs, active quotes + win rate, ongoing orders, rating, total pipeline + delivered projects), top AI-matched RFQs, active orders with progress, reputation box |
| Services Catalog | `/v/services` | `services_screen.dart`: search, category chips, cards with photo, title (Arabic when the app is), description, features, setup days and the price in the unit of its pricing model (`servicePrice`, e.g. "35,000 EGP / m²"); one sheet adds and edits (`AddEditServiceModal`): titles in both languages, category, pricing model (daily, fixed per event, per m² / unit, hourly, custom quote), price range, setup days, features, image (preset gallery or a link) |
| Company Profile & Portfolio | `/v/profile` | `vendor_profile_screen.dart`: cover and logo, rating, delivered projects, specialties, areas, bio, contacts (open the phone, mail or browser), gallery with a viewer; **Edit profile** sheet with both languages |
| RFQ Opportunities | `/v/rfqs`, `/v/rfq/:id` | `rfq_inbox_screen.dart` (search, status chips, `RfqTile` with AI match, deadline, budget), `rfq_detail_screen.dart` (AI factors, scope, requirements, organizer contact, and the quotation form with scope, advance, timeline and terms) |
| My Quotations | `/v/quotes` | `my_quotes_screen.dart`: four totals, search, status filter, organizer note, **View proposal** sheet, **Withdraw** |
| Service Orders | `/v/orders`, `/v/order/:id` | `orders/service_orders_screen.dart` (shared with the organizer): search, progress bar, milestones and advance on each card |
| Reviews & Feedback | `/v/reviews` | `reviews/vendor_reviews_screen.dart`: overall score, the four bars, reviews with **Reply** |
| KYC & Legal Documents | `/v/kyc` | `kyc_screen.dart` (`KycForm`): steps, two documents with their numbers, approval date once verified |
| Account & Payout | `/v/settings` | `vendor_settings_screen.dart`: availability, corporate bank account (copy IBAN), Instapay and wallet, payout schedule, three alert switches, one Save |
| Onboarding gate | any of the above | `vendor_widgets.dart` (`VendorGate`, `VendorOnboardingGate`): while the company is not VERIFIED every route but `/v/kyc`, `/v/account` and `/v/ai` shows the gate instead: the KYC form, or "under review" with the submitted numbers |

- Wrap a new vendor route in `VendorGate(child: ...)` in `router.dart` unless it must work for an unverified company.
- Shared pieces: `NetImage` (remote photo with a placeholder), `SearchBox`, `ProgressLine` (`widgets/common.dart`).
- The overview, profile and quotations numbers come from `GET /vendor/dashboard` and `GET /companies/:id`
  (`VendorStats`, `VendorProfile`); the mock repository sends every figure the website shows, so the demo never
  shows a dash.

## Super Admin screens (phase 6)

Every tab of the website's admin sidebar (`AdminLayout.tsx`) has a screen, in `lib/features/admin/` (and `governance/` for
users and disputes). The bar keeps Overview, Approvals, KYC and Users; the rest are `pushed: true` entries in "More"
(sections Platform Operations and Infrastructure & Config). The overview's quick-access grid opens all nine.

| Website tab | Route | Screen |
|---|---|---|
| Platform Overview | `/s/home` | `admin_home_screen.dart`: welcome banner with the live ribbon, the action-required queues (with the latest item of each), six metric cards with growth, the four sector boxes (ticketing, organizers, vendors, AI and gate), the growth chart, events by category and the module directory |
| Users & Roles | `/s/users` | `governance/admin_users_screen.dart`: search (name, e-mail, phone, company), role and status pills, an activity line, the dossier sheet (ID, joined, last active, counters, volume, suspension reason, audit trail, suspend / reactivate) and **Add New User** |
| Vendor KYC Queue and reviewer | `/s/kyc`, `/s/vendor/:id` | `kyc_queue_screen.dart` (search, Pending / Revision Req. / Verified / All pills with counts, contact and submitted date), `kyc_review_screen.dart` (document number, issue and expiry dates, vendor profile data, four compliance checks, Verify / Request revision / Reject) |
| Events Moderation Queue and audit | `/s/approvals`, `/s/event/:id` | `event_approvals_screen.dart` (search, Pending / Approved / Rejected / All), `event_review_screen.dart` (tiers and capacity, agenda, organizer details, AI scan, Approve / Reject, **Emergency suspend** for live events) |
| Categories & Taxonomy | `/s/categories` | `categories_screen.dart`: event and B2B service tabs, a card per category with icon, color, linked count and an active switch, and an add sheet |
| Disputes & Complaints | `/s/disputes`, `/s/dispute/:id` | `governance/admin_disputes_screen.dart` (unchanged) |
| System Telemetry & Health | `/s/health` | `system_health_screen.dart`: status ribbon, eight metric cards, the subsystem matrix, the gate / anti-replay and AI governance boxes and the live event stream |
| Broadcast Center | `/s/broadcast` | `broadcast_screen.dart`: audience, priority, channels, English and Arabic text, the estimated reach, and the history |
| Platform Settings | `/s/settings` | `platform_settings_screen.dart`: tabs All / AI / Payments / Governance, the model picker, temperature, tokens and fallback sliders, the feature switches, payment sandbox, commission, refund window, marketplace rules and maintenance mode; one Save |

- Category colors are data (`#RRGGBB` from the server), not theme colors: `core/category_style.dart` parses them and maps the
  website's lucide icon names to Material icons.
- A filter with four pills uses `Wrap`, not a horizontal list, so every pill is visible at 360 dp in both languages.
- The mock repository sends every figure the website prints, so the overview and health screens never show a dash.

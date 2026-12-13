# Aligning the app with the team repository

Decision (December 2026): the team repository **`mmed555/event-smart`** is the base of the whole
project. The app must match it in **API, features and design**. Clone it read-only at the start
of every alignment session:

```
git clone --depth 1 https://github.com/mmed555/event-smart /tmp/event-smart
```

Reference commit when this plan was written: `f7a5e58` (27 Nov 2026). If the team repo has moved
on, follow its current `main` and mention what changed in the PR description.

## The team's backend (first source for the API)

Since December 2026 the team's real server exists: **`profKarim22/event-smart-backend`** (Node.js,
Express, TypeScript, Prisma, Socket.IO). Its **`docs/openapi.json`** is the **first source for every
path, method, request body and response** the app's HTTP layer uses. Clone it read-only next to the
website repo:

```
git clone --depth 1 https://github.com/profKarim22/event-smart-backend /tmp/event-smart-backend
```

Reference commit when the HTTP layer was aligned: `83f2185` (4 Dec 2026). If it has moved on, diff
`docs/openapi.json` against that commit and say what changed in the PR description.

- Where `openapi.json` is unclear or disagrees with what the server does, the code in
  `src/modules/<module>/*.routes.ts`, `*.validation.ts` (Zod, `.strict()`: unknown fields are a 400)
  and `*.service.ts` decides, because that is what runs. List the disagreement in
  `docs/TEAM_CONTRACT_GAPS.md`.
- `docs/demo-accounts.md` in the backend lists the demo accounts. Mock mode uses the same e-mails
  and password, so one set of credentials works on both builds.
- Defaults: port `4000`, everything under `/api/v1`, Socket.IO on the server root.
- What the app needs and the backend does not have is listed under **"Missing in backend"** in
  `docs/TEAM_CONTRACT_GAPS.md`. The app keeps it on Mock (app-side data) or reports "not available
  on the server yet" (actions on server data); that file says which.

## Sources of truth, in order
1. **API:**
   - **`docs/openapi.json` in `profKarim22/event-smart-backend`, then that repo's code** (see above);
   - only for what the backend does not cover: `assets/phase1-analysis/phase1.md` §4 (API contracts,
     unified response format) and `docs/ARCHITECTURE.md` (endpoint list) in `mmed555/event-smart`.
2. **Field names and states:** `phase1.md` §3 (3NF database schema) and `docs/ARCHITECTURE.md` §3.
3. **Shapes the web actually uses, and every screen:** `frontend/src/` in the team repo:
   - `services/*.ts` (requests);
   - `types/*.ts` (models);
   - `context/AppContext.tsx` and `mock/*.ts` (demo data and flows);
   - `features/<role>/*View.tsx` (screens);
   - `tailwind.config.ts` (design tokens).
4. **When all of these are silent,** choose the closest consistent shape and list it in
   `docs/TEAM_CONTRACT_GAPS.md` (endpoint, request, response, why) for the team's backend developer.
   Never invent silently.

`docs/API_CONTRACT.md` (this repo) is **superseded**. Keep it only as history; do not follow it.

## API rules
- Base path `/api/v1`. Every response uses the envelope `{ success, data, meta, error }`. Errors
  carry `error.code` and `error.message`, and the app shows `error.message`.
- Endpoint names follow the backend's `openapi.json` (the team contract where the backend is silent). Examples:
  - `POST /checkins` → `POST /checkins/verify` with `{ token }`;
  - `/me` → `/users/me`;
  - organizer RFQs → `/rfq` and `/rfq/:id/quotations`;
  - awarding a quote → `PATCH /rfq/:id/select-vendor`;
  - waitlist → `/events/:id/waiting-list`;
  - cancelling → `POST /bookings/:id/cancel`;
  - KYC → `/companies/kyc`.
- Socket.IO, as the backend's code runs it: emit `join_event { eventId }`, listen for
  `attendance_update { eventId, checkedInCount, totalCapacity }`; notifications arrive as
  `notification` in the room `user:<id>`.
- Auth: the access token lives 15 minutes; on a 401 the app calls `POST /auth/refresh` once and
  retries (`lib/core/api_client.dart`). E-mail verification and password reset use the 64-character
  token from the e-mail, not a 6-digit code.
- Roles: the web uses `attendee | organizer | vendor | admin`. Super Admin is `admin` in the API and
  data; the UI label stays "Super Admin".
- Mock mode stays (empty `API_BASE_URL`). Mock data and flows mirror the team repo's
  `mock/*.ts` and `AppContext.tsx`, so the demo accounts and demo content match the website.

## Feature rule
- **The app has what the website has, for every role.** Use the role tab lists in
  `features/admin/AdminLayout.tsx`, `features/organizer/OrganizerLayout.tsx`,
  `features/vendor/VendorLayout.tsx`, and the public/attendee routes in `App.tsx`.
- **Remove** any app feature that is neither on the website nor in the team contract. Known
  candidates, to be confirmed against the team repo before removing:
  - the attendee complaints screen;
  - cancelling and deleting an event (editing stays: `PATCH /events/:id`);
  - anything else found during the comparison.

  List every removal in the PR description.
- Dark mode is kept as an app extra. The light theme must match the website.

## Design rule
- **Tokens from `tailwind.config.ts`:**
  - `brand.primary #2563EB`;
  - `brand.ai #4F46E5`;
  - `canvas #F8FAFC`;
  - `surface #FFFFFF`;
  - `sidebar #0F172A`;
  - `header #1E293B`;
  - status colors: success, pending and error, each with its background, and `aiMatch`;
  - the radii and shadows.
- **Fonts:** Plus Jakarta Sans (Latin), IBM Plex Sans Arabic (Arabic), JetBrains Mono (numbers and
  codes).
- **Phone adaptation of the web layout:**
  - the sidebar's main tabs become the bottom navigation;
  - the remaining tabs go in a "More" sheet;
  - tables become cards;
  - modals and drawers become bottom sheets or full screens.
- **Copy:** use the website's texts (EN and AR) for titles, labels and empty states.

## Screen map (website → app)

| Website | App today | Action |
|---|---|---|
| Landing, Search/Discovery, Event details, Speaker profile | home, explore, event_details | match; add speaker profile |
| Auth, Forgot / Reset password, Verify email | sign_in, forgot_password | match; add reset password and verify email |
| Tickets wallet, Profile, AI assistant | tickets, ticket_pass, profile, ai_assistant | match |
| Help center, Terms / Privacy, 403 / 500 / 404 | — | add |
| Organizer: overview, events, wizard, check-in, marketplace, quotes, orders, reviews | organizer home/events, create_event, scanner, vendors, service_orders, vendor_reviews | match |
| Organizer: command center, bookings, AI planner, RFQ management, settings | — | add |
| Vendor: overview, services, rfq-inbox, orders, reviews, kyc | vendor home, services, rfq inbox/detail, service_orders, kyc | match |
| Vendor: profile, my quotes, settings, onboarding gate | — | add |
| Admin: overview, users, kyc-queue, events-queue, disputes | admin home, admin_users, kyc queue/review, event approvals/review, admin_complaints | match (complaints → disputes as on the website) |
| Admin: categories, system health, broadcast, settings | — | add |

## Phases (one session and one PR each)
1. **Data layer:**
   - API client with `/api/v1`, the envelope and errors;
   - all HTTP repositories renamed to the team endpoints;
   - models aligned with the schema and the web types;
   - mock data mirrored from the team repo;
   - removals;
   - `docs/TEAM_CONTRACT_GAPS.md`.

   Screens may stay as they are in this phase.
2. **Design system:** tokens, fonts, shared components (cards, badges, buttons, inputs, sheets) and
   navigation (bottom bar + "More") restyled to the website.
3. **Public and attendee screens.**
4. **Organizer screens.**
5. **Vendor screens.**
6. **Super Admin screens.**

Every phase: `flutter analyze` and `flutter test` clean, EN + AR, light + dark, and merge after CI
as `CLAUDE.md` describes.

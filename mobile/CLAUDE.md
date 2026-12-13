# Eviq mobile (Flutter, Android)

Graduation project "AI Event Management & Recommendation System". This repo is the mobile app only;
the backend (Node.js/Express/TypeScript, MySQL + Prisma, Socket.IO, FastAPI AI service) is built by
another team.

## References — read before changing features
- **`docs/TEAM_ALIGNMENT.md` comes first.** The team repository `mmed555/event-smart` is the base
  of the project: the app matches its API, its features and its website design. That file says
  how, in which order of sources, and in which phases. Where it conflicts with anything below, it
  wins.
- `docs/TEAM_CONTRACT_GAPS.md` — what the team contract does not define yet (created in the first
  alignment phase).
- `docs/book.pdf` — project book: requirements UR-01..UR-20, use cases, diagrams, ERD.
- `docs/figma/` — older design screenshots. The team website now sets the design; use these only
  where the website has no equivalent.
- `docs/DESIGN_SYSTEM.md` — tokens, fonts, shared components and navigation (phase 2); read before touching UI.
- `docs/API_CONTRACT.md` — superseded by the team contract; history only.

## Rules
- Roles: attendee, organizer, vendor, superAdmin (`admin` in the team API and data). There is no
  Event Staff role; the organizer scans tickets (UR-11).
- The role always comes from the server. Role cards on sign-in only check that the account matches.
  Super Admin cannot self-register.
- Every repository has a Mock and an HTTP implementation; mock mode is on when `API_BASE_URL` is
  empty. New features need both.
- Theme: light and dark. Default follows the phone setting; a toggle in the Account screen
  (System / Light / Dark) overrides it and is remembered. Colors come from the theme, never
  hard-coded `Colors.white` or fixed hex values in widgets: use `context.colors.<token>`
  (`AppPalette` in `lib/core/theme.dart`; add a token there, with a light and a dark value, when
  none fits). `test/theme_test.dart` fails on `Colors.*` / `Color(0x..)` under `lib/features` and
  `lib/widgets`.
  The light theme is the team website's design (tokens, fonts, components, navigation):
  `docs/DESIGN_SYSTEM.md` says which widget to use and how to add a navigation entry. Build custom
  text styles for buttons, tabs and snackbars from `Theme.of(context).textTheme`, not a bare
  `TextStyle`, or they lose the font.
- Every user-visible string goes through `lib/core/l10n.dart` in English and Arabic (RTL).
- Totals, check-in (CONFIRMED -> USED) and KYC checks are decided by the server, not the app.
- Android only. APKs are built by `.github/workflows/build-apk.yml`; keep `flutter analyze` and
  `flutter test` clean. `.github/workflows/ci.yml` runs both on every PR (infos are fatal).
- Import Material through `lib/core/material.dart`, never `package:flutter/material.dart` directly
  (deprecated since Flutter 3.47; see the comment in that file).

## Workflow
- One branch and one PR per phase or feature. Run `flutter analyze` and `flutter test` before
  opening the PR.
- When the book and the design disagree, or the book is unclear, ask before implementing.
- Once CI passes, merge the PR yourself without waiting to be asked. Use a merge commit, not
  squash, so stacked PRs stay free of conflicts. Merge stacked PRs in order, retargeting the next
  one to `main` before merging it.
- Delete the branch after merging. If the session cannot (the git proxy refuses branch deletion),
  say which branches are left; "Automatically delete head branches" in the repository settings
  deletes them on merge.

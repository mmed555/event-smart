# Integration smoke — multi-service

Local stack used for FE-led integration. Mock fallback stays off (`VITE_ENABLE_MOCK_FALLBACK=false`). The AI runtime is FastAPI, not `ai-stub`.

## Services

| Service | Command | URL |
|---|---|---|
| MySQL 8 | local Laragon/MySQL | `localhost:3306` |
| Backend | `cd backend && npm run dev` | `http://localhost:5000/api/v1` |
| AI | `cd ai-service && uvicorn app.main:app --reload --host 127.0.0.1 --port 8000` | `http://localhost:8000/internal/v1` |
| Frontend | `cd frontend && npm run dev` | `http://localhost:5173` |

Demo password for seeded accounts: `DemoPass2026!`.

| Role | Email |
|---|---|
| Attendee | `ahmed@attendee.eg` |
| Organizer | `mona@techevents.eg` |
| Vendor | `karim@soundwave.eg` |
| Admin | `admin@eviq.eg` |

## Checklist

1. `GET /api/v1/health` returns success.
2. `GET /internal/v1/health` returns `status: ok`.
3. Login each role. Response includes `token`, string user id, and lowercase role.
4. `GET /events` returns the frontend event view model.
5. Attendee `GET /tickets/me` succeeds with the attendee token.
6. Guest `POST /ai/chat` with `{ message, language }` returns `reply`. A live FastAPI answer reports `source: AI`.
7. Organizer `GET /organizer/dashboard` succeeds.
8. Vendor `GET /vendor/dashboard` succeeds.
9. Admin `GET /admin/analytics` and `GET /admin/categories` succeed.
10. Open `http://localhost:5173`, sign in, and confirm the role portal loads live data rather than mock totals.

## Recorded run — 2026-12-13

Executed against the local stack with mock fallback disabled in `frontend/.env`.

| Check | Result |
|---|---|
| Backend health | HTTP 200, `success: true` |
| FastAPI health | `status: ok`, `provider: local` |
| Login attendee / organizer / vendor / admin | roles `attendee`, `organizer`, `vendor`, `admin`; `token` present; attendee id type `String` |
| `GET /events` | `success: true`, 1 item on the first page |
| Guest AI chat | `success: true`, reply length 51, 1 suggested event, `source: AI` |
| Organizer dashboard | `success: true` |
| Vendor dashboard | `success: true` |
| Admin analytics | `success: true`, `ticketsSold: 0` |
| Admin categories | `success: true`, 8 categories |
| Attendee tickets | `success: true`, 0 tickets |

Browser pass on the same stack:

| Screen | Result |
|---|---|
| Admin overview | Live counts: 7 users, 2 events, 1 published, 1 company |
| Organizer overview | Tech Events Egypt, Mona Adel, 2 events, 0 tickets, 0 EGP |
| Vendor overview | SoundWave Productions, Karim Abbas, live RFQ and contract rows |
| Attendee search | 1 active event, Cairo Tech Summit Demo 2026 |
| Attendee AI chat | Reply asked about event format, extracted city Cairo, suggested Cairo Tech Summit Demo 2026 |
| Attendee tickets | Empty wallet, 0 tickets |

Booking payment, gate scan, and Socket.IO room join were covered by earlier integration slices and are not repeated in this recorded run.

## Session refresh

The web client refreshes an expired access token through `POST /auth/refresh` and retries the failed request once. A failed refresh clears the session. Compatibility gap FE-BE-05 is closed.

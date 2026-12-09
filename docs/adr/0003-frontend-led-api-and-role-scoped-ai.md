# ADR-0003: Frontend-Led Public API and Role-Scoped AI Assistant

- **Status:** Accepted
- **Date:** 2026-12-09
- **Deciders:** Product owner (explicit direction)

## Context

The React frontend already encodes product UX contracts (field names, view models, Socket event names, assistant payloads). Historically the Node backend talked to a TypeScript **`ai-stub`** that does not match the real FastAPI app under `ai-service/`.

The product direction is:

1. Adjust the **backend public surface** to match the frontend (not the reverse).
2. The **AI runtime is FastAPI (`ai-service`)**, not the stub.
3. Align backend `aiClient` + docs + fallback to that FastAPI contract and the same product logic.
4. Make the in-app assistant **role-aware**: Attendee, Organizer, Vendor, and Admin each get role-appropriate help.

## Decision

1. **Frontend is the source of truth for the public `/api/v1` and Socket client contracts** used by the web app (request/response field names, view-oriented DTOs where the UI already depends on them, Socket event names the client emits/listens for).
2. **Prisma / DB enums remain `SCREAMING_SNAKE_CASE`.** Mapping between storage enums and frontend presentation values happens in backend presenters/parsers at the HTTP/Socket boundary.
3. **AI stays advisory (ADR-0002).** The backend still validates and enforces; the AI never mutates business rows autonomously.
4. **`ai-service` (Python FastAPI on `/internal/v1`) is the canonical AI microservice.** Default local/runtime target is `AI_SERVICE_URL=http://localhost:8000/internal/v1` pointing at FastAPI. The TypeScript `backend/ai-stub` is **not** the product server; it may remain only as an optional offline test double until verify scripts are migrated, then retired or demoted.
5. **In-process fallback** in the Node backend remains for when FastAPI is down (ADR-0002). Fallback is not a substitute architecture for the stub.
6. **`ai-service` implements the product assistant model**, including **role-scoped** behavior. The backend injects the authenticated user's role and allowed tool/context into every AI call. The frontend continues to call only `/api/v1/ai/*`.
7. Role scopes for the assistant (initial product intent):
   - **Attendee:** Q&A, discovery, event recommendations.
   - **Organizer:** logistics suggestions, help creating/managing events, reports/statistics for owned events.
   - **Vendor:** catalog/RFQ/quotation/order guidance for the vendor's own data.
   - **Admin (super admin):** platform reports, moderation/ops assistance within admin permissions.

## Consequences

- Backend work concentrates on presentation adapters, Zod input aliases, Socket compatibility, OpenAPI updates, and AI orchestration by role against **FastAPI**.
- Frontend changes stay minimal for wire compatibility; feature work can continue on UX.
- `docs/backend/ai-contract.md` and generated schemas must describe the **FastAPI** internal contract (role-aware), not the legacy stub shapes.
- Demo/verify scripts that boot `ai-stub` on `:8000` must be updated to start `ai-service` (or a FastAPI test harness) instead.
- Mobile Phase 2 clients will consume the same frontend-led public contract (or a versioned evolution of it).

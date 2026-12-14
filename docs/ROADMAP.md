# Development Roadmap

> Tracks implementation phases and their success criteria. Update status in each phase-completion PR.

| Phase | Milestone | Status | Success Criteria |
|---|---|:---:|---|
| **0** | Project Definition | ✅ Done | Approved master summary document |
| **1** | Analysis & Modeling | ✅ Done | `phase1.md`: 39 user stories, 3NF schema, 78-screen inventory, API contracts |
| **2** | Local Repo Preparation | ✅ Done | `.gitignore`, `CONTRIBUTING.md`, templates, `README.md`, `SECURITY.md`, `AGENTS.md`, CI |
| **3** | Core Backend | ✅ Done | Node.js/Express/Prisma: auth, RBAC, CRUD, migrations, presenters, Socket.IO, and `verify:*` suite pass `tsc --noEmit` + `npm run build` |
| **4** | AI Microservice | ✅ Done | FastAPI: NLP chat, hybrid recommendations, logistics, vendor matching pass `ruff` + `pytest` |
| **5** | Frontend Web App | ✅ Done | React/Vite/Tailwind: Foundations, Design System, Shared (S01–S10), Attendee (A01–A06), Admin (AD01–AD12), Vendor (V01–V16), & Organizer (O01–O25) portals implemented; API service layer & adapters created, code-splitting applied (main bundle ~300kB), Vitest suite green |
| **6** | Integration & Real-Time | ✅ Done | Socket.IO check-in, FE-led API compatibility (PR-A…G), FastAPI AI integration, and multi-service smoke run verified |
| **7** | Academic Book & Defense | 🔄 In Progress | Chapters 1–4 documented, live demo deck prepared |
| **8** | Mobile Companion (`mobile/`) | 🔄 In Progress | Flutter app (`eviq_mobile`) implemented with Mock & Live API repositories; remaining contract gaps tracked in `mobile/docs/TEAM_CONTRACT_GAPS.md` |

## Phase Dependencies

```mermaid
flowchart LR
    P0["Phase 0: Definition"] --> P1["Phase 1: Analysis"]
    P1 --> P2["Phase 2: Repo Setup"]
    P2 --> P3["Phase 3: Backend"]
    P2 --> P4["Phase 4: AI Service"]
    P3 --> P5["Phase 5: Frontend"]
    P3 & P4 --> P6["Phase 6: Integration"]
    P6 --> P7["Phase 7: Defense"]
```

## Implementation Sequence for Active Phases

### Phase 3 — Core Backend (Next)
1. Bootstrap `backend/` with Express + TypeScript + Prisma
2. Implement Identity & RBAC module (JWT, roles, permissions)
3. Implement Events module (CRUD, state machine, admin moderation)
4. Implement Ticketing module (bookings, payments mock, QR signing, atomic check-in)
5. Implement Marketplace module (KYC, RFQ, quotations, contracts, service orders)
6. Implement Notification engine (in-app + email stubs)
7. Socket.IO gateway for gate check-in rooms

### Phase 4 — AI Microservice
1. Bootstrap `ai-service/` with FastAPI + Pydantic
2. NLP slot extraction endpoint (`POST /internal/v1/nlp/chat`)
3. Hybrid recommendation engine (`POST /internal/v1/recommend/hybrid`)
4. Logistics resource planner (`POST /internal/v1/logistics/suggest`)
5. Vendor matching engine (`POST /internal/v1/rfq/match`)

### Phase 5 — Frontend
1. Bootstrap `frontend/` with React 18 + Vite + Tailwind + TypeScript
2. Shared/System screens (S01–S10): login, register, error pages
3. Attendee screens (A01–A15): discovery, AI chat, booking, ticket wallet
4. Organizer screens (O01–O25): dashboard, event wizard, gate scanner, RFQ management
5. Vendor screens (V01–V16): onboarding, KYC, service catalog, quotation submission
6. Admin screens (AD01–AD12): KYC queue, event moderation, analytics

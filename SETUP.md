# Smart Event (Eviq) — Complete Setup & Running Guide

This guide walks you through setting up and running the entire **Smart Event (Eviq)** platform locally: **MySQL 8.0**, **Backend (Node.js/Express/Prisma)**, **AI Microservice (Python/FastAPI)**, **Frontend Web (React/Vite)**, and the **Flutter Mobile App**.

---

## 1. Prerequisites

Install the following tools before starting:

| Tool | Minimum Version | Purpose |
|---|---|---|
| **Git** | `2.40+` | Clone the repository |
| **Node.js & npm** | `20.x+` (LTS) | Backend API & Frontend Web |
| **Python** | `3.11+` | AI Microservice (FastAPI) |
| **MySQL** | `8.0+` (or Laragon / XAMPP / Docker) | Primary relational database |
| **Flutter SDK** *(optional)* | `3.x+` + Android Studio / ADB | Mobile app (Android / iOS) |

> **Tip (Windows):** If you use **Laragon**, MySQL `8.0` is already available on `localhost:3306` with user `root` and an empty password by default.

---

## 2. Clone the Repository

```bash
git clone https://github.com/mmed555/event-smart.git
cd event-smart
```

---

## 3. Database Setup (MySQL 8.0)

1. Start your MySQL server on port `3306`.
2. Create the main database (and optional test database):

```sql
CREATE DATABASE IF NOT EXISTS event_smart CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS event_smart_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

---

## 4. Quick Start on Windows (One-Click Launchers)

After configuring `backend/.env` and running Prisma migrations + seed (see Section 5.1 once), you can start the entire web stack with a single double-click or command:

```bat
start-all.bat
```

This opens three terminal windows automatically:
- **AI Microservice:** `http://127.0.0.1:8000` (Swagger docs at `/docs`)
- **Backend API:** `http://localhost:5000` (Swagger docs at `/api/docs` when enabled)
- **Frontend Web:** `http://localhost:5173` (opens automatically in your browser)

Individual launchers are also available:
- `start-ai.bat` — creates `.venv`, installs Python dependencies, copies `.env.example`, and starts Uvicorn.
- `start-backend.bat` — installs `node_modules`, copies `.env.example`, and starts `npm run dev`.
- `start-frontend.bat` — installs `node_modules` and starts Vite dev server.
- `start-mobile.bat` — detects an Android emulator or USB device via `adb`, forwards port `5000`, and launches Flutter in Live Mode.

---

## 5. Manual Setup (Step-by-Step)

### 5.1 Backend API (`backend/` — Port `5000`)

```bash
cd backend
npm install
```

Create your environment file:

```bash
# Windows PowerShell / CMD:
copy .env.example .env
# macOS / Linux:
cp .env.example .env
```

Edit `backend/.env` and ensure at minimum:
- `DATABASE_URL="mysql://root@localhost:3306/event_smart"` (update user/password if your MySQL uses a password)
- Replace `<replace-with-...>` placeholders for `JWT_SECRET`, `QR_SIGNING_SECRET`, `AI_SERVICE_API_KEY`, and `ADMIN_PASSWORD` with strong local values (32+ characters).
- Set `API_DOCS_ENABLED=true` if you want Swagger UI at `http://localhost:5000/api/docs`.

Run Prisma migrations and seed the demo data:

```bash
npx prisma generate
npx prisma migrate dev
npm run db:seed
```

Start the backend server:

```bash
npm run dev
```

Verify health: open `http://localhost:5000/api/v1/health` (or `/api/docs` if enabled).

---

### 5.2 AI Microservice (`ai-service/` — Port `8000`)

```bash
cd ai-service
python -m venv .venv
```

Activate the virtual environment and install dependencies:

- **Windows (PowerShell):**
  ```powershell
  .\.venv\Scripts\Activate.ps1
  pip install -r requirements-dev.txt
  ```
- **Windows (CMD):**
  ```bat
  .venv\Scripts\activate.bat
  pip install -r requirements-dev.txt
  ```
- **macOS / Linux:**
  ```bash
  source .venv/bin/activate
  pip install -r requirements-dev.txt
  ```

Create `ai-service/.env` from `.env.example`:

```bash
copy .env.example .env   # or cp .env.example .env
```

#### Choosing an AI Provider (`AI_PROVIDER`)
| Mode | `AI_PROVIDER` | Requirements | Notes |
|---|---|---|---|
| **Local (Default)** | `local` | None (100% offline & free) | Deterministic bilingual Arabic/English NLP, recommendations, and logistics planner. |
| **OpenRouter** | `openrouter` | `OPENROUTER_API_KEY` | Supports free/paid OpenRouter models (e.g. `nvidia/nemotron-3.5-lightning:free`), falls back to local on error. |
| **Google Gemini** | `external` | `GEMINI_API_KEY` | Uses Gemini API (`gemini-2.0-flash`), falls back to local on error. |

> **Important:** If you set `INTERNAL_API_KEY` in `ai-service/.env`, make sure it matches `AI_SERVICE_API_KEY` in `backend/.env`. Leaving `INTERNAL_API_KEY` empty disables key enforcement in local dev.

Start the FastAPI server:

```bash
uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

Interactive OpenAPI docs: `http://127.0.0.1:8000/docs`.

---

### 5.3 Frontend Web App (`frontend/` — Port `5173`)

```bash
cd frontend
npm install
copy .env.example .env   # or cp .env.example .env
npm run dev
```

Open `http://localhost:5173` in your browser.

Key variables in `frontend/.env`:
- `VITE_API_BASE_URL=http://localhost:5000/api/v1`
- `VITE_SOCKET_URL=http://localhost:5000`
- `VITE_ENABLE_MOCK_FALLBACK=false` (set to `true` only if you want offline UI preview without running the backend).

---

### 5.4 Mobile App (`mobile/` — Flutter)

```bash
cd mobile
flutter pub get
```

Run in **Live Mode** connected to your local backend:

- **Android Emulator** (uses `10.0.2.2` to reach host `localhost`):
  ```bash
  flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000
  ```
- **Physical Android Device via USB:**
  ```bash
  adb reverse tcp:5000 tcp:5000
  flutter run --dart-define=API_BASE_URL=http://localhost:5000
  ```
- **Or simply run `start-mobile.bat`** on Windows, which auto-detects emulators vs. physical devices.

---

## 6. Seeded Demo Accounts

After running `npm run db:seed` inside `backend/`, you can sign in immediately with these accounts (password for all: **`DemoPass2026!`**):

| Role | Email | Password | Capabilities |
|---|---|---|---|
| **Attendee** | `ahmed@attendee.eg` | `DemoPass2026!` | Browse events, AI chat discovery, book tickets, view QR wallet |
| **Organizer** | `mona@techevents.eg` | `DemoPass2026!` | Create events, AI Logistics Planner, publish RFQs, award vendor bids, live gate QR scanner |
| **Vendor** | `karim@soundwave.eg` | `DemoPass2026!` | Upload KYC docs, browse open RFQs, submit quotations, track service orders |
| **Admin** | `admin@eviq.eg` | `DemoPass2026!` | Review event submissions, verify vendor KYC, manage users & disputes |

---

## 7. Running Tests & Verification

Run all unit tests across the four modules:

```bash
# 1. Backend unit tests & TypeScript build
cd backend
npx tsc --noEmit
npm test

# 2. Frontend unit tests & production build
cd ../frontend
npx tsc --noEmit
npx vitest run
npm run build

# 3. AI Microservice tests
cd ../ai-service
.venv\Scripts\python.exe -m pytest -q   # or: pytest -q

# 4. Mobile tests
cd ../mobile
flutter test --no-pub
```

---

## 8. Troubleshooting

- **Backend fails to connect to MySQL (`P1001`):** Ensure MySQL is running on port `3306` and `DATABASE_URL` in `backend/.env` matches your username/password and database name (`event_smart`).
- **AI Chat falls back to keyword search or times out:** Verify `ai-service` is running on `http://127.0.0.1:8000` and `AI_SERVICE_API_KEY` matches `INTERNAL_API_KEY` (or leave `INTERNAL_API_KEY` empty in local dev).
- **CORS error on Frontend:** Confirm `CORS_ORIGINS=http://localhost:5173` in `backend/.env`.
- **Flutter on physical phone cannot reach backend:** Run `adb reverse tcp:5000 tcp:5000` and use `--dart-define=API_BASE_URL=http://localhost:5000`.

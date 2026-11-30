# Smart Event AI Service

Internal FastAPI microservice (`/internal/v1`, port `8000`) for the Smart Event platform.

> **Golden Rule (ADR-0002):** every output is an *advisory suggestion*. This service never writes to
> the database or executes business actions. The Node.js backend validates, the user confirms.
> If this service is down, the backend falls back to keyword/SQL search.

## Endpoints

| Method | Path | Capability |
|---|---|---|
| GET | `/internal/v1/health` | Readiness probe |
| POST | `/internal/v1/nlp/chat` | AI-01/02 conversational discovery + slot extraction (Arabic/English) |
| POST | `/internal/v1/recommend/hybrid` | AI-03 hybrid recommendations (content + history + popularity + urgency) |
| POST | `/internal/v1/logistics/suggest` | AI-04 rule-based logistics resource plan |
| POST | `/internal/v1/rfq/match` | AI-05 six-factor vendor matching (KYC-verified vendors only) |

Contracts: [`docs/AI_ROADMAP.md`](../docs/AI_ROADMAP.md) §4. All responses use `{ success, data, error }`.
Interactive docs: <http://127.0.0.1:8000/docs>.

## Run locally

Requires Python 3.11+.

```powershell
cd ai-service
python -m venv .venv
.venv\Scripts\activate            # Linux/macOS: source .venv/bin/activate
pip install -r requirements-dev.txt
copy .env.example .env            # Linux/macOS: cp .env.example .env
uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

Production dependencies only: `pip install -r requirements.txt`.

## Verify

```powershell
ruff check .
pytest
```

## Configuration (`.env`)

| Variable | Default | Purpose |
|---|---|---|
| `AI_PROVIDER` | `local` | `local` (offline, free) or `external` (Gemini) |
| `GEMINI_API_KEY` | empty | Required only for `external`; never commit it |
| `GEMINI_MODEL` | `gemini-2.0-flash` | External model name |
| `EXTERNAL_TIMEOUT_SECONDS` | `10` | External request timeout |
| `LOG_LEVEL` | `INFO` | JSON log level |

With `AI_PROVIDER=external`, any failure (network, quota, malformed output) silently falls back to the
local engine. External output is validated against local category/city whitelists.

## Error behavior

- Invalid payload: HTTP `422` with `{ success: false, error: { code: "VALIDATION_ERROR", details } }`.
- Unexpected failure: HTTP `200` with `{ success: false, error: { code: "INTERNAL_ERROR" } }` so the
  backend can switch to its fallback instead of crashing.

## Docker

```bash
docker build -t smart-event-ai .
docker run -p 8000:8000 --env-file .env smart-event-ai
```

## Notes

- Logistics unit rates in `app/core/logistics/standards.py` are **sample estimates**, not supplier
  quotes. Replace them with operations-approved prices before commercial use.
- This service has no authentication; expose it only on a private network reachable by the backend.
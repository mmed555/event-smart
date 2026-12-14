"""Optional external (Gemini) NLP engine. Output is validated against local whitelists.

Any failure (network, quota, malformed JSON) raises ExternalProviderError so the caller can
fall back to the local engine. The API key is sent in a header and never logged.
"""

import json
from datetime import UTC, date, datetime, time

import httpx

from app.config import Settings
from app.constants import EventFormat
from app.core.nlp.prompts import build_conversational_prompt, build_extraction_prompt
from app.core.reference_data import find_category, find_governorate
from app.schemas.nlp import ConversationMessage, DateRange, ExtractedSlots


class ExternalProviderError(Exception):
    """Raised when the external engine cannot produce a usable result."""


def _as_float(value: object) -> float | None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    return float(value) if value >= 0 else None


def _as_date(value: object) -> date | None:
    if not isinstance(value, str):
        return None
    try:
        return date.fromisoformat(value[:10])
    except ValueError:
        return None


def _parse_format(value: object) -> EventFormat | None:
    try:
        return EventFormat(str(value).upper()) if value else None
    except ValueError:
        return None


def slots_from_payload(payload: dict) -> ExtractedSlots:
    """Convert untrusted model output into validated slots (unknown values become None)."""
    category = find_category(payload.get("category"))
    governorate = find_governorate(payload.get("location"))
    start = _as_date(payload.get("date_start"))
    end = _as_date(payload.get("date_end")) or start

    date_range = None
    if start and end:
        low, high = min(start, end), max(start, end)
        date_range = DateRange(
            start=datetime.combine(low, time.min, tzinfo=UTC),
            end=datetime.combine(high, time.max.replace(microsecond=0), tzinfo=UTC),
        )

    free_only = payload.get("free_only")
    return ExtractedSlots(
        category=category.name if category else None,
        format=_parse_format(payload.get("format")),
        location=governorate.name if governorate else None,
        budget_min=_as_float(payload.get("budget_min")),
        budget_max=_as_float(payload.get("budget_max")),
        free_only=free_only if isinstance(free_only, bool) else None,
        date_range=date_range,
    )


def extract_with_gemini(
    message: str,
    history: list[ConversationMessage],
    settings: Settings,
    *,
    client: httpx.Client | None = None,
    now: datetime | None = None,
) -> ExtractedSlots:
    if settings.gemini_api_key is None:
        raise ExternalProviderError("GEMINI_API_KEY is not configured")

    today_iso = (now or datetime.now(UTC)).date().isoformat()
    url = f"{settings.gemini_base_url}/models/{settings.gemini_model}:generateContent"
    body = {
        "contents": [{"parts": [{"text": build_extraction_prompt(message, history, today_iso)}]}],
        "generationConfig": {"responseMimeType": "application/json", "temperature": 0},
    }
    headers = {"x-goog-api-key": settings.gemini_api_key.get_secret_value()}

    owns_client = client is None
    http = client or httpx.Client(timeout=settings.external_timeout_seconds)
    try:
        response = http.post(url, json=body, headers=headers)
        response.raise_for_status()
        text = response.json()["candidates"][0]["content"]["parts"][0]["text"]
        payload = json.loads(text)
        if not isinstance(payload, dict):
            raise ExternalProviderError("Unexpected JSON shape from external engine")
        return slots_from_payload(payload)
    except ExternalProviderError:
        raise
    except (httpx.HTTPError, KeyError, IndexError, TypeError, ValueError) as exc:
        raise ExternalProviderError(type(exc).__name__) from exc
    finally:
        if owns_client:
            http.close()


def chat_with_gemini(
    message: str,
    history: list[ConversationMessage],
    settings: Settings,
    *,
    locale: str,
    user_role: str,
    role_context: dict | None = None,
    client: httpx.Client | None = None,
    now: datetime | None = None,
) -> tuple[str, ExtractedSlots, bool]:
    """Flexible conversational reply + validated slot extraction via Gemini."""
    if settings.gemini_api_key is None:
        raise ExternalProviderError("GEMINI_API_KEY is not configured")

    today_iso = (now or datetime.now(UTC)).date().isoformat()
    url = f"{settings.gemini_base_url}/models/{settings.gemini_model}:generateContent"
    prompt = build_conversational_prompt(
        message, history, today_iso, locale, user_role, role_context
    )
    body = {
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {"responseMimeType": "application/json", "temperature": 0.4},
    }
    headers = {"x-goog-api-key": settings.gemini_api_key.get_secret_value()}

    owns_client = client is None
    http = client or httpx.Client(timeout=settings.external_timeout_seconds)
    try:
        response = http.post(url, json=body, headers=headers)
        response.raise_for_status()
        text = response.json()["candidates"][0]["content"]["parts"][0]["text"]
        payload = json.loads(text)
        if not isinstance(payload, dict) or not isinstance(payload.get("reply_text"), str):
            raise ExternalProviderError("Unexpected JSON shape from external chat")
        slots_raw = payload.get("slots") if isinstance(payload.get("slots"), dict) else {}
        slots = slots_from_payload(slots_raw)
        is_search = bool(payload.get("is_search", False))
        return payload["reply_text"].strip(), slots, is_search
    except ExternalProviderError:
        raise
    except (httpx.HTTPError, KeyError, IndexError, TypeError, ValueError) as exc:
        raise ExternalProviderError(type(exc).__name__) from exc
    finally:
        if owns_client:
            http.close()

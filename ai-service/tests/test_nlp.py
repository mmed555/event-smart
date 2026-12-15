import httpx
import pytest

from app.config import Settings
from app.core.nlp.date_parser import extract_date_range
from app.core.nlp.dialogue_state import chat_with_user
from app.core.nlp.external_provider import (
    ExternalProviderError,
    chat_with_openrouter,
    extract_with_gemini,
    extract_with_openrouter,
    slots_from_payload,
)
from app.core.nlp.slot_extractor import extract_budget, extract_slots
from app.schemas.nlp import ChatRequest
from app.utils.arabic_preprocessor import preprocess_text

FULL_MESSAGE = "عايز مؤتمر تكنولوجيا حضوري في القاهرة الأسبوع الجاي بميزانية 500 جنيه"


def test_extracts_all_five_slots_from_egyptian_arabic(now):
    slots = extract_slots(FULL_MESSAGE, now)
    assert slots.category == "Technology"
    assert slots.format == "IN_PERSON"
    assert slots.location == "Cairo"
    assert slots.budget_max == 500
    assert slots.date_range is not None
    assert slots.date_range.start.date().isoformat() == "2026-11-30"
    assert slots.date_range.end.date().isoformat() == "2026-12-06"


def test_extracts_from_english(now):
    slots = extract_slots("I want an online business event in Alexandria under 1,200 EGP", now)
    assert slots.category == "Business"
    assert slots.format == "ONLINE"
    assert slots.location == "Alexandria"


def test_short_keywords_do_not_match_inside_words():
    assert extract_slots("chair").category is None
    assert extract_slots("عايز ايفنت تك").category == "Technology"


@pytest.mark.parametrize(
    ("text", "expected"),
    [
        ("ميزانيتي 300", (None, 300.0, None)),
        ("من 100 الى 500 جنيه", (100.0, 500.0, None)),
        ("between 50 and 80 egp", (50.0, 80.0, None)),
        ("اقل من ٢٠٠ جنيه", (None, 200.0, None)),
        ("budget 2k", (None, 2000.0, None)),
        ("عايز حاجة مجانية", (None, 0.0, True)),
        ("يوم 2026-12-01", (None, None, None)),
    ],
)
def test_budget_extraction(text, expected):
    assert extract_budget(preprocess_text(text)) == expected


@pytest.mark.parametrize(
    ("text", "start", "end"),
    [
        ("النهارده", "2026-11-25", "2026-11-25"),
        ("بكرة", "2026-11-26", "2026-11-26"),
        ("بعد بكرة", "2026-11-27", "2026-11-27"),
        ("الأسبوع الجاي", "2026-11-30", "2026-12-06"),
        ("الأسبوع ده", "2026-11-25", "2026-11-29"),
        ("نهاية الأسبوع", "2026-11-27", "2026-11-28"),
        ("الجمعة الجاية", "2026-11-27", "2026-11-27"),
        ("next monday", "2026-11-30", "2026-11-30"),
        ("الشهر ده", "2026-11-25", "2026-11-30"),
        ("الشهر الجاي", "2026-12-01", "2026-12-31"),
        ("يوم 2026-12-01", "2026-12-01", "2026-12-01"),
    ],
)
def test_date_expressions(text, start, end, now):
    result = extract_date_range(preprocess_text(text), now)
    assert result is not None
    assert result.start.date().isoformat() == start
    assert result.end.date().isoformat() == end


def test_no_date_returns_none(now):
    assert extract_date_range(preprocess_text("مؤتمر تكنولوجيا"), now) is None


def test_complete_request_is_complete(local_settings, now):
    request = ChatRequest(session_id="s1", message=FULL_MESSAGE, locale="ar")
    result = chat_with_user(request, local_settings, now)
    assert result.is_complete is True
    assert result.missing_slots == []
    assert result.query_filters.category_slug == "technology"
    assert result.query_filters.city == "Cairo"
    assert result.query_filters.max_price == 500
    assert result.query_filters.date_from == "2026-11-30"


def test_incomplete_request_asks_for_next_missing_slot(local_settings, now):
    request = ChatRequest(session_id="s1", message="عايز ايفنت تك الأسبوع الجاي", locale="ar")
    result = chat_with_user(request, local_settings, now)
    assert result.is_complete is False
    assert result.missing_slots == ["format", "location", "budget"]
    assert "حضورية" in result.reply_text


def test_reply_is_localized(local_settings, now):
    request = ChatRequest(session_id="s1", message="tech event", locale="en-US")
    result = chat_with_user(request, local_settings, now)
    assert request.locale == "en"
    assert result.reply_text.startswith("Do you prefer")


def test_multi_turn_history_is_merged(local_settings, now):
    request = ChatRequest(
        session_id="s1",
        message="في القاهرة وميزانيتي 300",
        history=[
            {"sender": "USER", "text": "عايز مؤتمر تكنولوجيا"},
            {"sender": "ASSISTANT", "text": "تحب الفعالية تكون في أنهي مدينة؟"},
            {"sender": "USER", "text": "حضوري الأسبوع الجاي"},
        ],
    )
    result = chat_with_user(request, local_settings, now)
    assert result.is_complete is True
    assert result.extracted_slots.category == "Technology"
    assert result.extracted_slots.location == "Cairo"


def test_free_only_counts_as_budget(local_settings, now):
    request = ChatRequest(session_id="s1", message="فعالية موسيقى مجانية اونلاين في الجيزة بكرة")
    result = chat_with_user(request, local_settings, now)
    assert result.is_complete is True
    assert result.query_filters.free_only is True
    assert result.query_filters.max_price == 0


# --- external (Gemini) engine ------------------------------------------------


def _external_settings() -> Settings:
    return Settings(ai_provider="external", gemini_api_key="test-key", _env_file=None)


def _gemini_client(payload_text: str, status: int = 200) -> httpx.Client:
    def handler(request: httpx.Request) -> httpx.Response:
        assert request.headers["x-goog-api-key"] == "test-key"
        assert "key=" not in str(request.url)
        body = {"candidates": [{"content": {"parts": [{"text": payload_text}]}}]}
        return httpx.Response(status, json=body)

    return httpx.Client(transport=httpx.MockTransport(handler))


def test_external_output_is_validated_against_whitelists(now):
    payload = (
        '{"category": "Technology", "format": "hybrid", "location": "Cairo", "budget_max": 400,'
        ' "budget_min": -5, "free_only": null, "date_start": "2026-12-01", "date_end": null}'
    )
    slots = extract_with_gemini(
        "x", [], _external_settings(), client=_gemini_client(payload), now=now
    )
    assert slots.category == "Technology"
    assert slots.format == "HYBRID"
    assert slots.budget_min is None
    assert slots.budget_max == 400
    assert slots.date_range.start.date().isoformat() == "2026-12-01"


def test_external_unknown_values_become_none():
    slots = slots_from_payload({"category": "Hacking", "location": "Mars", "format": "TELEPORT"})
    assert slots.category is None
    assert slots.location is None
    assert slots.format is None


def test_external_failure_raises_and_dialogue_falls_back(now, monkeypatch):
    with pytest.raises(ExternalProviderError):
        extract_with_gemini(
            "x", [], _external_settings(), client=_gemini_client("not json"), now=now
        )

    def boom(*_args, **_kwargs):
        raise ExternalProviderError("down")

    monkeypatch.setattr("app.core.nlp.dialogue_state.extract_with_gemini", boom)
    request = ChatRequest(session_id="s1", message=FULL_MESSAGE)
    result = chat_with_user(request, _external_settings(), now)
    assert result.is_complete is True  # local engine still answered


def test_external_not_used_without_key():
    settings = Settings(ai_provider="external", gemini_api_key=None, _env_file=None)
    assert settings.external_enabled is False
    or_settings = Settings(ai_provider="openrouter", openrouter_api_key=None, _env_file=None)
    assert or_settings.external_enabled is False


def _openrouter_settings() -> Settings:
    return Settings(
        ai_provider="openrouter",
        openrouter_api_key="or-test-key",
        openrouter_model="google/gemma-3-27b-it:free",
        _env_file=None,
    )


def _openrouter_client(content: str, status: int = 200) -> httpx.Client:
    def handler(request: httpx.Request) -> httpx.Response:
        assert request.headers["authorization"] == "Bearer or-test-key"
        body = {"choices": [{"message": {"content": content}}]}
        return httpx.Response(status, json=body)

    return httpx.Client(transport=httpx.MockTransport(handler))


def test_openrouter_extract_and_chat_strip_markdown_fences(now):
    extract_payload = (
        '```json\n{"category": "Technology", "format": "online", "location": "Cairo",'
        ' "budget_max": 300, "budget_min": null, "free_only": false,'
        ' "date_start": null, "date_end": null}\n```'
    )
    slots = extract_with_openrouter(
        "tech online cairo",
        [],
        _openrouter_settings(),
        client=_openrouter_client(extract_payload),
        now=now,
    )
    assert slots.category == "Technology"
    assert slots.format == "ONLINE"
    assert slots.location == "Cairo"

    chat_payload = (
        '```json\n{"reply_text": "إليك فعاليات التكنولوجيا الأونلاين المتاحة.",'
        ' "is_search": true, "slots": {"category": "Technology", "format": "ONLINE"}}\n```'
    )
    reply, chat_slots, is_search = chat_with_openrouter(
        "عايز مؤتمر تكنولوجيا أونلاين",
        [],
        _openrouter_settings(),
        locale="ar",
        user_role="ATTENDEE",
        client=_openrouter_client(chat_payload),
        now=now,
    )
    assert "التكنولوجيا" in reply
    assert is_search is True
    assert chat_slots.category == "Technology"
    assert chat_slots.format == "ONLINE"

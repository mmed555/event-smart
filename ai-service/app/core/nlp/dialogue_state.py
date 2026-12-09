"""Dialogue state tracking: merge slots across turns and decide what to ask next."""

from datetime import datetime

from app.config import Settings, get_settings
from app.constants import REQUIRED_SLOTS, ChatSender
from app.core.messages import translate
from app.core.nlp.external_provider import ExternalProviderError, extract_with_gemini
from app.core.nlp.slot_extractor import extract_slots
from app.core.reference_data import find_category
from app.schemas.nlp import ChatRequest, ChatResponseData, ExtractedSlots, QueryFilters
from app.utils.logger import get_logger

logger = get_logger("nlp")


def merge_slots(base: ExtractedSlots, update: ExtractedSlots) -> ExtractedSlots:
    """Values from `update` win; unset (None) values keep what `base` already knew."""
    merged = base.model_dump()
    for field, value in update.model_dump().items():
        if value is not None:
            merged[field] = value
    # A new explicit budget replaces an older "free" request and vice versa.
    if update.free_only:
        merged["budget_min"], merged["budget_max"] = None, 0.0
    elif update.budget_max is not None:
        merged["free_only"] = None
    return ExtractedSlots.model_validate(merged)


def collect_local_slots(request: ChatRequest, now: datetime | None = None) -> ExtractedSlots:
    """Re-read every USER turn in order, then the latest message (multi-turn slot filling)."""
    slots = ExtractedSlots()
    user_turns = [m.text for m in request.history if m.sender == ChatSender.USER]
    for text in [*user_turns, request.message]:
        slots = merge_slots(slots, extract_slots(text, now))
    return slots


def find_missing_slots(slots: ExtractedSlots) -> list[str]:
    missing = []
    for name in REQUIRED_SLOTS:
        if name == "budget":
            filled = slots.budget_max is not None or slots.free_only is True
        else:
            filled = getattr(slots, name) is not None
        if not filled:
            missing.append(name)
    return missing


def build_query_filters(slots: ExtractedSlots) -> QueryFilters:
    category = find_category(slots.category)
    return QueryFilters(
        category_slug=category.slug if category else None,
        format=slots.format,
        city=slots.location,
        min_price=slots.budget_min,
        max_price=slots.budget_max,
        free_only=slots.free_only,
        date_from=slots.date_range.start.date().isoformat() if slots.date_range else None,
        date_to=slots.date_range.end.date().isoformat() if slots.date_range else None,
    )


def _resolve_slots(
    request: ChatRequest, settings: Settings, now: datetime | None
) -> ExtractedSlots:
    local = collect_local_slots(request, now)
    if not settings.external_enabled:
        return local
    try:
        external = extract_with_gemini(request.message, request.history, settings, now=now)
    except ExternalProviderError as exc:
        logger.warning("external NLP failed, using local engine", extra={"reason": str(exc)})
        return local
    return merge_slots(local, external)


def chat_with_user(
    request: ChatRequest, settings: Settings | None = None, now: datetime | None = None
) -> ChatResponseData:
    settings = settings or get_settings()
    slots = _resolve_slots(request, settings, now)
    missing = find_missing_slots(slots)

    if missing:
        reply = translate(f"ask_{missing[0]}", request.locale)
    else:
        reply = translate("chat_complete", request.locale)

    role = (request.user_role or "ATTENDEE").upper()
    if role == "ORGANIZER":
        prefix = (
            "وضع المنظم: أقدر أساعدك في التخطيط واللوجستيات لفعالياتك. "
            if request.locale == "ar"
            else "Organizer mode: I can help plan logistics for your events. "
        )
        reply = prefix + reply
    elif role == "VENDOR":
        prefix = (
            "وضع المورد: أقدر أساعدك حول الكتالوج وطلبات التسعير. "
            if request.locale == "ar"
            else "Vendor mode: I can help with catalog and RFQ guidance. "
        )
        reply = prefix + reply
    elif role == "ADMIN":
        prefix = (
            "وضع الإدارة: أقدر ألخص تقارير التشغيل ضمن صلاحياتك. "
            if request.locale == "ar"
            else "Admin mode: I can summarize ops reports within your permissions. "
        )
        reply = prefix + reply

    return ChatResponseData(
        is_complete=not missing,
        missing_slots=missing,
        extracted_slots=slots,
        reply_text=reply,
        query_filters=build_query_filters(slots),
    )

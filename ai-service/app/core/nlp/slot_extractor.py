"""Local (offline) slot extraction: category, format, location, budget, date range."""

import re
from datetime import datetime

from app.constants import EventFormat
from app.core.nlp.date_parser import extract_date_range
from app.core.reference_data import load_categories, load_governorates
from app.schemas.nlp import ExtractedSlots
from app.utils.arabic_preprocessor import normalize_arabic, preprocess_text

_SHORT_KEYWORD_LENGTH = 3

_FORMAT_KEYWORDS: tuple[tuple[EventFormat, tuple[str, ...]], ...] = (
    (EventFormat.HYBRID, ("هجين", "هجينة", "هايبرد", "hybrid")),
    (
        EventFormat.ONLINE,
        ("اونلاين", "اون لاين", "اوه لاين", "online", "عن بعد", "virtual", "افتراضي", "remote"),
    ),
    (
        EventFormat.IN_PERSON,
        (
            "حضوري",
            "حضورية",
            "من المقر",
            "في المقر",
            "بالمقر",
            "في المكان",
            "في الموقع",
            "وجها لوجه",
            "اوفلاين",
            "اوف لاين",
            "offline",
            "physical",
            "in person",
            "in-person",
            "onsite",
            "face to face",
        ),
    ),
)
_FREE_KEYWORDS = ("مجاني", "مجانا", "ببلاش", "بلاش", "free")

_NUMBER = r"(\d+(?:[.,]\d+)?)\s*(k\b|الف)?"
_CURRENCY = r"(?:جنيه|egp|\ble\b|pounds?|ج\.م|\bجم\b|\bl\.e\b)"
_ISO_DATE = re.compile(r"\b\d{4}-\d{2}-\d{2}\b")
_RANGE = re.compile(
    r"(?:من|from|between)?\s*" + _NUMBER + r"\s*(?:الي|حتي|لحد|to|and|-)\s*" + _NUMBER
    + r"\s*" + _CURRENCY
)  # fmt: skip
_CURRENCY_AMOUNT = re.compile(_NUMBER + r"\s*" + _CURRENCY)
_BUDGET_KEYWORD_AMOUNT = re.compile(
    r"(?:ميزانيه|ميزانيتي|budget|اقل من|under|below|max(?:imum)?|حد اقصي|اقصي|لحد|up to)"
    r"\s*(?:هي|is|of|:)?\s*" + _NUMBER
)


def _to_amount(number: str, multiplier: str | None) -> float:
    value = float(number.replace(",", "."))
    return value * 1000 if multiplier else value


def _contains(text: str, keyword: str) -> bool:
    """Substring match for long keywords; whole-word match for short or Latin ones."""
    if len(keyword) <= _SHORT_KEYWORD_LENGTH or keyword.isascii():
        return re.search(rf"(?<!\w){re.escape(keyword)}(?!\w)", text) is not None
    return keyword in text


def _best_match(text: str, entries, *, label):
    """Pick the entry whose matched keywords are most numerous, then longest."""
    best, best_score = None, (0, 0)
    for entry in entries:
        matched = [kw for kw in entry.keywords if _contains(text, kw)]
        if not matched:
            continue
        score = (len(matched), max(len(kw) for kw in matched))
        if score > best_score:
            best, best_score = entry, score
    return label(best) if best else None


def extract_category(text: str) -> str | None:
    return _best_match(text, load_categories(), label=lambda c: c.name)


def extract_location(text: str) -> str | None:
    return _best_match(text, load_governorates(), label=lambda g: g.name)


def extract_format(text: str) -> EventFormat | None:
    for event_format, keywords in _FORMAT_KEYWORDS:
        if any(_contains(text, normalize_arabic(keyword)) for keyword in keywords):
            return event_format
    return None


def extract_budget(text: str) -> tuple[float | None, float | None, bool | None]:
    """Return (budget_min, budget_max, free_only)."""
    text = _ISO_DATE.sub(" ", text)

    if any(_contains(text, normalize_arabic(keyword)) for keyword in _FREE_KEYWORDS):
        return None, 0.0, True

    range_match = _RANGE.search(text)
    if range_match:
        low = _to_amount(range_match.group(1), range_match.group(2))
        high = _to_amount(range_match.group(3), range_match.group(4))
        return min(low, high), max(low, high), None

    for pattern in (_CURRENCY_AMOUNT, _BUDGET_KEYWORD_AMOUNT):
        match = pattern.search(text)
        if match:
            return None, _to_amount(match.group(1), match.group(2)), None

    return None, None, None


def extract_slots(message: str, now: datetime | None = None) -> ExtractedSlots:
    """Extract all slots from one user message using offline rules."""
    text = preprocess_text(message)
    budget_min, budget_max, free_only = extract_budget(text)
    return ExtractedSlots(
        category=extract_category(text),
        format=extract_format(text),
        location=extract_location(text),
        budget_min=budget_min,
        budget_max=budget_max,
        free_only=free_only,
        date_range=extract_date_range(text, now),
    )

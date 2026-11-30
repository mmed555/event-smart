"""Relative / absolute date expression parsing (Arabic + English). Expects normalized text."""

import calendar
import re
from datetime import UTC, date, datetime, time, timedelta

from app.constants import WEEK_START_WEEKDAY, WEEKEND_WEEKDAYS
from app.schemas.nlp import DateRange

_ISO_DATE = re.compile(r"\b(\d{4})-(\d{2})-(\d{2})\b")

_WEEKDAYS = {
    "الاثنين": 0, "الاتنين": 0, "monday": 0,
    "الثلاثاء": 1, "التلات": 1, "tuesday": 1,
    "الاربعاء": 2, "الاربع": 2, "wednesday": 2,
    "الخميس": 3, "thursday": 3,
    "الجمعه": 4, "friday": 4,
    "السبت": 5, "saturday": 5,
    "الاحد": 6, "sunday": 6,
}  # fmt: skip
_QUALIFIER = r"(?:\s+(?:الجاي|الجايه|القادم|القادمه|next))?"
_WEEKDAY_PATTERN = re.compile(
    r"(?:next\s+)?\b(" + "|".join(sorted(_WEEKDAYS, key=len, reverse=True)) + r")\b" + _QUALIFIER
)

_DAY_AFTER_TOMORROW = ("بعد بكره", "بعد غد", "day after tomorrow")
_TOMORROW = ("بكره", "غدا", "tomorrow")
_TODAY = ("النهارده", "انهارده", "اليوم", "today")
_WEEKEND = ("نهايه الاسبوع", "الويك اند", "weekend")
_NEXT_WEEK = ("الاسبوع الجاي", "الاسبوع القادم", "الاسبوع اللي جاي", "next week")
_THIS_WEEK = ("الاسبوع ده", "الاسبوع دا", "هذا الاسبوع", "this week")
_NEXT_MONTH = ("الشهر الجاي", "الشهر القادم", "next month")
_THIS_MONTH = ("الشهر ده", "الشهر دا", "هذا الشهر", "this month")


def _any(text: str, phrases: tuple[str, ...]) -> bool:
    return any(phrase in text for phrase in phrases)


def _day_range(start: date, end: date | None = None) -> DateRange:
    end = end or start
    return DateRange(
        start=datetime.combine(start, time.min, tzinfo=UTC),
        end=datetime.combine(end, time.max.replace(microsecond=0), tzinfo=UTC),
    )


def _parse_iso_dates(text: str) -> list[date]:
    found: list[date] = []
    for year, month, day in _ISO_DATE.findall(text):
        try:
            found.append(date(int(year), int(month), int(day)))
        except ValueError:
            continue
    return found


def _next_weekday(today: date, target: int, strictly_after: bool) -> date:
    delta = (target - today.weekday()) % 7
    if delta == 0 and strictly_after:
        delta = 7
    return today + timedelta(days=delta)


def _week_start_after(today: date) -> date:
    delta = (WEEK_START_WEEKDAY - today.weekday()) % 7 or 7
    return today + timedelta(days=delta)


def extract_date_range(text: str, now: datetime | None = None) -> DateRange | None:
    """Return the requested date window or None when no date expression is present."""
    today = (now or datetime.now(UTC)).date()

    iso_dates = _parse_iso_dates(text)
    if iso_dates:
        return _day_range(min(iso_dates), max(iso_dates))

    if _any(text, _DAY_AFTER_TOMORROW):
        return _day_range(today + timedelta(days=2))
    if _any(text, _TOMORROW):
        return _day_range(today + timedelta(days=1))
    if _any(text, _TODAY):
        return _day_range(today)

    if _any(text, _WEEKEND):
        first, last = WEEKEND_WEEKDAYS
        start = today if today.weekday() in WEEKEND_WEEKDAYS else _next_weekday(today, first, False)
        end = _next_weekday(start, last, False)
        return _day_range(start, end)

    if _any(text, _NEXT_WEEK):
        start = _week_start_after(today)
        return _day_range(start, start + timedelta(days=6))
    if _any(text, _THIS_WEEK):
        week_end = today + timedelta(days=6 - today.weekday())
        return _day_range(today, week_end)

    if _any(text, _NEXT_MONTH):
        first_of_next = (today.replace(day=1) + timedelta(days=32)).replace(day=1)
        last_day = calendar.monthrange(first_of_next.year, first_of_next.month)[1]
        return _day_range(first_of_next, first_of_next.replace(day=last_day))
    if _any(text, _THIS_MONTH):
        last_day = calendar.monthrange(today.year, today.month)[1]
        return _day_range(today, today.replace(day=last_day))

    weekday_match = _WEEKDAY_PATTERN.search(text)
    if weekday_match:
        matched = weekday_match.group(0)
        qualified = matched.startswith("next") or matched.strip() != weekday_match.group(1)
        target = _WEEKDAYS[weekday_match.group(1)]
        return _day_range(_next_weekday(today, target, strictly_after=qualified))

    return None

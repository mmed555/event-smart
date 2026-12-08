"""Individual factor evaluators for the six-factor vendor match (each returns 0..1)."""

import math

from app.constants import (
    MATCH_EXPERIENCE_SATURATION_ORDERS,
    MATCH_SAME_REGION_LOCATION_SCORE,
    MATCH_UNKNOWN_RATE_BUDGET_SCORE,
)
from app.core.reference_data import region_of
from app.utils.arabic_preprocessor import normalize_arabic


def _normalized_set(values: list[str]) -> set[str]:
    return {normalize_arabic(value) for value in values if value}


def matched_services(required: list[str], offered: list[str]) -> int:
    return len(_normalized_set(required) & _normalized_set(offered))


def service_match(required: list[str], offered: list[str]) -> float:
    """Jaccard index between required services and the vendor's service keys."""
    required_set, offered_set = _normalized_set(required), _normalized_set(offered)
    union = required_set | offered_set
    if not union:
        return 0.0
    return len(required_set & offered_set) / len(union)


def availability(has_conflicting_bookings: bool) -> float:
    return 0.0 if has_conflicting_bookings else 1.0


def location_proximity(vendor_city: str, event_city: str) -> float:
    if not vendor_city or not event_city:
        return 0.0
    if normalize_arabic(vendor_city) == normalize_arabic(event_city):
        return 1.0
    vendor_region, event_region = region_of(vendor_city), region_of(event_city)
    if vendor_region and vendor_region == event_region:
        return MATCH_SAME_REGION_LOCATION_SCORE
    return 0.0


def experience(completed_orders: int) -> float:
    return min(1.0, math.log1p(completed_orders) / math.log1p(MATCH_EXPERIENCE_SATURATION_ORDERS))


def budget_alignment(estimated_rate: float | None, max_budget: float) -> float:
    """1.0 when within budget (or no budget given); shrinks as the rate exceeds the budget."""
    if max_budget <= 0:
        return 1.0
    if estimated_rate is None:
        return MATCH_UNKNOWN_RATE_BUDGET_SCORE
    if estimated_rate <= max_budget:
        return 1.0
    return max(0.0, max_budget / estimated_rate)

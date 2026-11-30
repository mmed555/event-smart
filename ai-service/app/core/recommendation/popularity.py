"""Popularity/quality and urgency signals."""

import math
from datetime import datetime

from app.constants import (
    REC_MAX_RATING,
    REC_POPULARITY_WEIGHT_BOOKINGS,
    REC_POPULARITY_WEIGHT_RATING,
    REC_POPULARITY_WEIGHT_VIEWS,
    REC_URGENCY_DECAY_DAYS,
    REC_URGENCY_WINDOW_DAYS,
)
from app.schemas.recommend import EventCandidate

SECONDS_PER_DAY = 86_400


def min_max(values: list[float]) -> list[float]:
    """Min-max scale to 0..1; a constant series scales to 0 (no differentiating signal)."""
    if not values:
        return []
    low, high = min(values), max(values)
    if high == low:
        return [0.0 for _ in values]
    return [(value - low) / (high - low) for value in values]


def popularity_scores(events: list[EventCandidate]) -> list[float]:
    views = min_max([float(event.views_count) for event in events])
    bookings = min_max([float(event.bookings_count) for event in events])
    scores = []
    for event, view_score, booking_score in zip(events, views, bookings, strict=True):
        rating = event.avg_rating / REC_MAX_RATING
        scores.append(
            REC_POPULARITY_WEIGHT_RATING * rating
            + REC_POPULARITY_WEIGHT_VIEWS * view_score
            + REC_POPULARITY_WEIGHT_BOOKINGS * booking_score
        )
    return scores


def days_until(event: EventCandidate, now: datetime) -> float:
    start = event.start_date
    if start.tzinfo is None:
        start = start.replace(tzinfo=now.tzinfo)
    return (start - now).total_seconds() / SECONDS_PER_DAY


def urgency_score(days_left: float) -> float:
    """Exponential decay for events within the window; started/finished or far events score 0."""
    if days_left < 0 or days_left > REC_URGENCY_WINDOW_DAYS:
        return 0.0
    return math.exp(-days_left / REC_URGENCY_DECAY_DAYS)

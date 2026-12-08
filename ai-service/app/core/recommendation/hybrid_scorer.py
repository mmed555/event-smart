"""Hybrid ranking: S = 0.35*content + 0.30*history + 0.20*popularity + 0.15*urgency."""

import math
from datetime import UTC, datetime

from app.constants import (
    REC_REASON_CONTENT_THRESHOLD,
    REC_REASON_POPULARITY_THRESHOLD,
    REC_REASON_URGENCY_THRESHOLD,
    REC_WEIGHT_CONTENT,
    REC_WEIGHT_HISTORY,
    REC_WEIGHT_POPULARITY,
    REC_WEIGHT_URGENCY,
)
from app.core.messages import translate
from app.core.recommendation.collaborative import history_affinity
from app.core.recommendation.content_based import content_scores
from app.core.recommendation.popularity import days_until, popularity_scores, urgency_score
from app.schemas.recommend import HybridRecRequest, RecommendationItem
from app.utils.arabic_preprocessor import normalize_arabic


def recommend_events(
    request: HybridRecRequest, now: datetime | None = None
) -> list[RecommendationItem]:
    now = now or datetime.now(UTC)
    events = request.candidate_events
    if not events:
        return []

    content = content_scores(events, request.user_interests)
    popularity = popularity_scores(events)
    affinity = history_affinity(request.booking_history_categories)
    user_city = normalize_arabic(request.user_city)
    locale = request.locale

    ranked: list[tuple[float, int, RecommendationItem]] = []
    for event, content_score, popularity_score in zip(events, content, popularity, strict=True):
        history_score = affinity.get(normalize_arabic(event.category), 0.0)
        days_left = days_until(event, now)
        urgency = urgency_score(days_left)

        score = (
            REC_WEIGHT_CONTENT * content_score
            + REC_WEIGHT_HISTORY * history_score
            + REC_WEIGHT_POPULARITY * popularity_score
            + REC_WEIGHT_URGENCY * urgency
        )
        score = round(min(1.0, max(0.0, score)), 4)

        reasons: list[str] = []
        if content_score >= REC_REASON_CONTENT_THRESHOLD:
            reasons.append(translate("rec_content", locale))
        if history_score > 0:
            reasons.append(translate("rec_history", locale))
        if user_city and normalize_arabic(event.city) == user_city:
            reasons.append(translate("rec_city", locale, city=event.city))
        if popularity_score >= REC_REASON_POPULARITY_THRESHOLD:
            reasons.append(translate("rec_popular", locale))
        if urgency >= REC_REASON_URGENCY_THRESHOLD:
            reasons.append(translate("rec_soon", locale, days=max(1, math.ceil(days_left))))
        if not reasons:
            reasons.append(translate("rec_general", locale))

        item = RecommendationItem(
            event_id=event.id,
            score=score,
            score_percentage=round(score * 100),
            reasons=reasons,
        )
        ranked.append((score, event.id, item))

    ranked.sort(key=lambda row: (-row[0], row[1]))
    return [item for _, _, item in ranked[: request.limit]]

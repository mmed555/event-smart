"""Contracts for POST /internal/v1/recommend/hybrid (AI-03)."""

from datetime import datetime

from pydantic import BaseModel, Field

from app.constants import DEFAULT_LOCALE, REC_DEFAULT_LIMIT, REC_MAX_CANDIDATES, REC_MAX_LIMIT
from app.schemas.common import Locale


class EventCandidate(BaseModel):
    id: int
    title: str
    description: str = ""
    category: str
    city: str
    price: float = Field(default=0, ge=0)
    start_date: datetime
    views_count: int = Field(default=0, ge=0)
    bookings_count: int = Field(default=0, ge=0)
    capacity: int | None = Field(default=None, ge=0)
    avg_rating: float = Field(default=0, ge=0, le=5)


class HybridRecRequest(BaseModel):
    user_id: int
    user_interests: list[str] = Field(default_factory=list)
    user_city: str = ""
    booking_history_categories: list[str] = Field(default_factory=list)
    candidate_events: list[EventCandidate] = Field(max_length=REC_MAX_CANDIDATES)
    limit: int = Field(default=REC_DEFAULT_LIMIT, ge=1, le=REC_MAX_LIMIT)
    locale: Locale = DEFAULT_LOCALE


class RecommendationItem(BaseModel):
    event_id: int
    score: float
    score_percentage: int
    reasons: list[str]


class RecResponse(BaseModel):
    recommendations: list[RecommendationItem]

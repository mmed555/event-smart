"""Contracts for POST /internal/v1/rfq/match (AI-05)."""

from datetime import date

from pydantic import BaseModel, Field

from app.constants import DEFAULT_LOCALE, MATCH_MAX_CANDIDATES
from app.schemas.common import Locale


class EventDates(BaseModel):
    start: date
    end: date


class VendorCandidate(BaseModel):
    id: int
    company_name: str
    city: str = ""
    service_keys: list[str] = Field(default_factory=list)
    verified_kyc: bool = False
    avg_rating: float = Field(default=0, ge=0, le=5)
    total_reviews: int = Field(default=0, ge=0)
    completed_orders: int = Field(default=0, ge=0)
    has_conflicting_bookings: bool = False
    estimated_base_rate: float | None = Field(default=None, ge=0)


class VendorMatchRequest(BaseModel):
    rfq_id: int
    required_services: list[str] = Field(min_length=1)
    event_city: str = ""
    event_dates: EventDates | None = None
    max_budget: float = Field(default=0, ge=0)
    candidate_vendors: list[VendorCandidate] = Field(max_length=MATCH_MAX_CANDIDATES)
    locale: Locale = DEFAULT_LOCALE


class FactorScores(BaseModel):
    service_match: float
    availability: float
    rating_score: float
    location_proximity: float
    experience: float
    budget_alignment: float

    def rounded(self, digits: int = 4) -> "FactorScores":
        return FactorScores(**{k: round(v, digits) for k, v in self.model_dump().items()})


class VendorMatchItem(BaseModel):
    vendor_id: int
    company_name: str
    match_score: float
    match_percentage: int = Field(ge=0, le=100)
    rank: int = Field(ge=1)
    factor_scores: FactorScores
    reasons: list[str]


class MatchResponse(BaseModel):
    matches: list[VendorMatchItem]

"""Contracts for POST /internal/v1/logistics/suggest (AI-04)."""

from pydantic import BaseModel, Field

from app.constants import (
    DEFAULT_LOCALE,
    LOGISTICS_MAX_ATTENDEES,
    LOGISTICS_MAX_DURATION_DAYS,
    Priority,
    ResourceCategory,
)
from app.schemas.common import Locale


class LogisticsRequest(BaseModel):
    event_type: str = Field(min_length=1, max_length=64)
    expected_attendees: int = Field(gt=0, le=LOGISTICS_MAX_ATTENDEES)
    venue_type: str = Field(min_length=1, max_length=64)
    estimated_budget: float = Field(ge=0)
    duration_days: int = Field(default=1, ge=1, le=LOGISTICS_MAX_DURATION_DAYS)
    locale: Locale = DEFAULT_LOCALE


class CostRange(BaseModel):
    min: float = Field(ge=0)
    max: float = Field(ge=0)


class ResourceItem(BaseModel):
    category: ResourceCategory
    service_key: str
    item_name: str
    quantity: int = Field(gt=0)
    unit: str
    specification: str
    priority: Priority
    estimated_cost_range: CostRange


class EventSummary(BaseModel):
    capacity: int
    type: str
    venue_type: str
    duration_days: int
    total_estimated_cost: float
    total_cost_range: CostRange
    within_budget: bool


class LogisticsResponse(BaseModel):
    event_summary: EventSummary
    requirements: list[ResourceItem]

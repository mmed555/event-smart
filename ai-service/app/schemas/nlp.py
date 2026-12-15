"""Contracts for POST /internal/v1/nlp/chat (AI-01 & AI-02)."""

from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field

from app.constants import (
    DEFAULT_LOCALE,
    MAX_HISTORY_MESSAGES,
    MAX_MESSAGE_LENGTH,
    ChatSender,
    EventFormat,
)
from app.schemas.common import Locale


class ConversationMessage(BaseModel):
    sender: ChatSender
    text: str = Field(max_length=MAX_MESSAGE_LENGTH)


class ChatRequest(BaseModel):
    session_id: str = Field(min_length=1, max_length=128)
    message: str = Field(min_length=1, max_length=MAX_MESSAGE_LENGTH)
    history: list[ConversationMessage] = Field(
        default_factory=list, max_length=MAX_HISTORY_MESSAGES
    )
    locale: Locale = DEFAULT_LOCALE
    # Injected by Node backend from JWT (never trust client role alone).
    user_role: str | None = Field(
        default=None,
        description="ATTENDEE | ORGANIZER | VENDOR | ADMIN",
        max_length=32,
    )
    # Optional role-scoped DB summary injected by Node backend (read-only advisory context).
    role_context: dict[str, Any] | None = Field(default=None)
    # Previously persisted slots from backend so long conversations never forget earlier slots.
    current_slots: dict[str, Any] | None = Field(default=None)


class DateRange(BaseModel):
    start: datetime
    end: datetime


class ExtractedSlots(BaseModel):
    category: str | None = None
    format: EventFormat | None = None
    location: str | None = None
    budget_min: float | None = Field(default=None, ge=0)
    budget_max: float | None = Field(default=None, ge=0)
    free_only: bool | None = None
    date_range: DateRange | None = None


class QueryFilters(BaseModel):
    category_slug: str | None = None
    format: EventFormat | None = None
    city: str | None = None
    min_price: float | None = None
    max_price: float | None = None
    free_only: bool | None = None
    date_from: str | None = None
    date_to: str | None = None


class ChatResponseData(BaseModel):
    is_complete: bool
    is_search: bool = True
    missing_slots: list[str] = Field(default_factory=list)
    extracted_slots: ExtractedSlots
    reply_text: str
    query_filters: QueryFilters
    suggested_action: dict[str, Any] | None = None

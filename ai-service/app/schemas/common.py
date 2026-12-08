"""Unified response envelope and shared field types."""

from typing import Annotated, Any, Generic, Literal, TypeVar

from pydantic import BaseModel, BeforeValidator

from app.constants import ErrorCode

T = TypeVar("T")


def _coerce_locale(value: Any) -> Any:
    """Accept 'ar', 'AR', 'ar-EG', 'en_US' ... and reduce to the base language code."""
    if isinstance(value, str):
        return value.strip().lower().replace("_", "-").split("-")[0]
    return value


Locale = Annotated[Literal["ar", "en"], BeforeValidator(_coerce_locale)]


class ApiError(BaseModel):
    code: str
    message: str
    details: list[dict[str, Any]] | None = None


class ApiResponse(BaseModel, Generic[T]):
    success: bool
    data: T | None = None
    error: ApiError | None = None


def ok(data: Any) -> ApiResponse:
    return ApiResponse(success=True, data=data, error=None)


def fail(code: ErrorCode, message: str, details: list[dict[str, Any]] | None = None) -> ApiResponse:
    return ApiResponse(
        success=False, data=None, error=ApiError(code=code.value, message=message, details=details)
    )

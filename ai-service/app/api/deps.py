"""FastAPI dependencies."""

import hmac
from typing import Annotated

from fastapi import Depends, Header, HTTPException, status

from app.config import Settings, get_settings

SettingsDep = Annotated[Settings, Depends(get_settings)]


def verify_internal_key(
    settings: SettingsDep,
    x_internal_key: Annotated[str | None, Header(alias="X-Internal-Key")] = None,
) -> None:
    """Enforce shared internal API key when AI_INTERNAL_KEY is configured."""
    if settings.ai_internal_key is None:
        return
    expected = settings.ai_internal_key.get_secret_value().strip()
    if not expected:
        return
    if not x_internal_key or not hmac.compare_digest(x_internal_key, expected):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or missing internal API key",
        )

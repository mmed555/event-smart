from fastapi import APIRouter
from pydantic import BaseModel

from app.api.deps import SettingsDep
from app.constants import SERVICE_NAME, SERVICE_VERSION
from app.schemas.common import ApiResponse, ok

router = APIRouter(tags=["health"])


class HealthData(BaseModel):
    status: str
    service: str
    version: str
    provider: str


@router.get("/health", response_model=ApiResponse[HealthData])
def health_check(settings: SettingsDep) -> ApiResponse:
    return ok(
        HealthData(
            status="ok",
            service=SERVICE_NAME,
            version=SERVICE_VERSION,
            provider="external" if settings.external_enabled else "local",
        )
    )

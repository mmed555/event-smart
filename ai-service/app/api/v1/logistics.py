from fastapi import APIRouter

from app.core.logistics.rules_engine import estimate_logistics
from app.schemas.common import ApiResponse, ok
from app.schemas.logistics import LogisticsRequest, LogisticsResponse

router = APIRouter(tags=["logistics"])


@router.post("/logistics/suggest", response_model=ApiResponse[LogisticsResponse])
def suggest_logistics(request: LogisticsRequest) -> ApiResponse:
    return ok(estimate_logistics(request))

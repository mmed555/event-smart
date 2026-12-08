from fastapi import APIRouter

from app.core.recommendation.hybrid_scorer import recommend_events
from app.schemas.common import ApiResponse, ok
from app.schemas.recommend import HybridRecRequest, RecResponse

router = APIRouter(tags=["recommend"])


@router.post("/recommend/hybrid", response_model=ApiResponse[RecResponse])
def recommend_hybrid(request: HybridRecRequest) -> ApiResponse:
    return ok(RecResponse(recommendations=recommend_events(request)))

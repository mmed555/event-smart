from fastapi import APIRouter

from app.core.matching.matcher import match_vendors
from app.schemas.common import ApiResponse, ok
from app.schemas.matching import MatchResponse, VendorMatchRequest

router = APIRouter(tags=["matching"])


@router.post("/rfq/match", response_model=ApiResponse[MatchResponse])
def match_rfq_vendors(request: VendorMatchRequest) -> ApiResponse:
    return ok(MatchResponse(matches=match_vendors(request)))

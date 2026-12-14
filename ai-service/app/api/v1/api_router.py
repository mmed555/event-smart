from fastapi import APIRouter, Depends

from app.api.deps import verify_internal_key
from app.api.v1 import health, logistics, matching, nlp, recommend

api_router = APIRouter()
api_router.include_router(health.router)
_protected = [Depends(verify_internal_key)]
api_router.include_router(nlp.router, dependencies=_protected)
api_router.include_router(recommend.router, dependencies=_protected)
api_router.include_router(logistics.router, dependencies=_protected)
api_router.include_router(matching.router, dependencies=_protected)

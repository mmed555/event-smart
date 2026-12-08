from fastapi import APIRouter

from app.api.v1 import health, logistics, matching, nlp, recommend

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(nlp.router)
api_router.include_router(recommend.router)
api_router.include_router(logistics.router)
api_router.include_router(matching.router)

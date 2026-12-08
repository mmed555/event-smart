from fastapi import APIRouter

from app.api.deps import SettingsDep
from app.core.nlp.dialogue_state import chat_with_user
from app.schemas.common import ApiResponse, ok
from app.schemas.nlp import ChatRequest, ChatResponseData

router = APIRouter(tags=["nlp"])


@router.post("/nlp/chat", response_model=ApiResponse[ChatResponseData])
def nlp_chat(request: ChatRequest, settings: SettingsDep) -> ApiResponse:
    return ok(chat_with_user(request, settings))

"""Smart Event AI Microservice entry point.

All outputs are advisory suggestions (ADR-0002): this service never writes to the database or
executes business actions; the Node.js backend validates and the user confirms.
"""

from fastapi import FastAPI, Request
from fastapi.encoders import jsonable_encoder
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

from app.api.v1.api_router import api_router
from app.config import get_settings
from app.constants import API_PREFIX, SERVICE_VERSION, ErrorCode
from app.schemas.common import fail
from app.utils.logger import configure_logging, get_logger

configure_logging(get_settings().log_level)
logger = get_logger("main")

app = FastAPI(
    title="Smart Event AI",
    description="Internal AI microservice (advisory only) for the Smart Event platform.",
    version=SERVICE_VERSION,
)
app.include_router(api_router, prefix=API_PREFIX)


@app.exception_handler(RequestValidationError)
async def validation_error_handler(_: Request, exc: RequestValidationError) -> JSONResponse:
    details = [
        {"loc": [str(part) for part in error["loc"]], "msg": error["msg"], "type": error["type"]}
        for error in exc.errors()
    ]
    body = fail(ErrorCode.VALIDATION_ERROR, "Invalid request payload", details)
    return JSONResponse(status_code=422, content=jsonable_encoder(body))


@app.exception_handler(Exception)
async def unexpected_error_handler(request: Request, exc: Exception) -> JSONResponse:
    """Never crash the backend: log the failure type and return a structured error (HTTP 200)."""
    logger.error(
        "unhandled error", extra={"path": request.url.path, "error_type": type(exc).__name__}
    )
    body = fail(ErrorCode.INTERNAL_ERROR, "The AI service could not process this request")
    return JSONResponse(status_code=200, content=jsonable_encoder(body))

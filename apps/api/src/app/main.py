from fastapi import FastAPI, Request, HTTPException
from fastapi.responses import JSONResponse
from fastapi.exceptions import RequestValidationError

from .core.request_id import get_or_create_request_id
from .core.config import REQUEST_ID_HEADER
from .core.logging import configure_logging, get_logger

configure_logging()
log = get_logger("aipm")

app = FastAPI(title="AIPM API", version="0.1.0")

@app.middleware("http")
async def request_id_middleware(request: Request, call_next):
    rid = get_or_create_request_id(request)
    response = await call_next(request)
    response.headers[REQUEST_ID_HEADER] = rid
    return response

def _err(code: str, message: str, request_id: str, details):
    return {"error": {"code": code, "message": message, "request_id": request_id, "details": details}}

@app.exception_handler(HTTPException)
async def http_exc(request: Request, exc: HTTPException):
    rid = get_or_create_request_id(request)
    code = "unauthorized" if exc.status_code == 401 else \
           "not_found" if exc.status_code == 404 else \
           "conflict" if exc.status_code == 409 else "server_error"
    return JSONResponse(status_code=exc.status_code, content=_err(code, str(exc.detail), rid, None))

@app.exception_handler(RequestValidationError)
async def validation_exc(request: Request, exc: RequestValidationError):
    rid = get_or_create_request_id(request)
    return JSONResponse(status_code=422, content=_err("validation", "Validation Error", rid, exc.errors()))

@app.exception_handler(Exception)
async def unhandled_exc(request: Request, exc: Exception):
    rid = get_or_create_request_id(request)
    log.exception("unhandled_error request_id=%s path=%s", rid, request.url.path)
    return JSONResponse(status_code=500, content=_err("server_error", "Internal Server Error", rid, None))

@app.get("/health")
def health():
    return {"ok": True}

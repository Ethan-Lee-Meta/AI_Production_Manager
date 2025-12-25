import secrets
from fastapi import Request
from .config import REQUEST_ID_HEADER

_ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

def new_request_id() -> str:
    return "".join(secrets.choice(_ALPHABET) for _ in range(26))

def get_or_create_request_id(request: Request) -> str:
    rid = getattr(request.state, "request_id", None)
    if rid:
        return rid
    incoming = request.headers.get(REQUEST_ID_HEADER)
    rid = incoming.strip() if incoming else new_request_id()
    request.state.request_id = rid
    return rid

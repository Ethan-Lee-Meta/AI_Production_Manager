import os

def env(name: str, default: str | None = None) -> str | None:
    v = os.getenv(name)
    return v if v is not None else default

AIPM_ENV = env("AIPM_ENV", "local")
AIPM_DATABASE_URL = env("AIPM_DATABASE_URL", "sqlite:///./data/app.db")
AIPM_STORAGE_ROOT = env("AIPM_STORAGE_ROOT", "./data/storage")
AIPM_EXPORT_ROOT = env("AIPM_EXPORT_ROOT", "./data/storage/exports")
AIPM_THUMBS_ROOT = env("AIPM_THUMBS_ROOT", "./data/storage/thumbs")
REQUEST_ID_HEADER = env("AIPM_REQUEST_ID_HEADER", "X-Request-Id") or "X-Request-Id"

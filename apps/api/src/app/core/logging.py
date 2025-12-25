import logging
import os

def configure_logging() -> None:
    level = os.getenv("AIPM_LOG_LEVEL", "INFO").upper()
    logging.basicConfig(level=level, format="%(asctime)s %(levelname)s %(name)s %(message)s")

def get_logger(name: str) -> logging.Logger:
    return logging.getLogger(name)

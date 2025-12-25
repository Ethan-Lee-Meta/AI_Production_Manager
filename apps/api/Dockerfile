FROM python:3.11.9-slim
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PIP_DISABLE_PIP_VERSION_CHECK=1
COPY pyproject.toml /app/pyproject.toml
COPY src /app/src
RUN python -m pip install --upgrade pip && pip install -e ".[dev]"
EXPOSE 7000
CMD ["python","-m","uvicorn","app.main:app","--host","0.0.0.0","--port","7000"]

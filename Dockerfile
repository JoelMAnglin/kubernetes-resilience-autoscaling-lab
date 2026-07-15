FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app
RUN addgroup --system appgroup \
    && adduser --system --ingroup appgroup --uid 10001 appuser
COPY pyproject.toml ./
COPY src ./src
RUN pip install .

USER 10001:10001
EXPOSE 8080
CMD ["uvicorn", "resilience_lab.gateway:app", "--host", "0.0.0.0", "--port", "8080", "--no-access-log"]


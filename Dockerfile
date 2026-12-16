FROM ghcr.io/astral-sh/uv:python3.14-alpine AS builder
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy
ENV UV_PYTHON_DOWNLOADS=0

WORKDIR /app

RUN --mount=type=cache,target=/root/.cache/uv \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    uv sync --locked --no-install-project --no-dev

FROM python:3.14-alpine
ENV PYTHONUNBUFFERED=1

WORKDIR /app

COPY --from=builder /app/.venv /app/.venv
COPY --chmod=755 <<-"EOF" /app/.venv/bin/healthcheck
#!/app/.venv/bin/python
import os, sys, urllib.request

host = os.getenv("HOST") or "127.0.0.1"
host = "127.0.0.1" if host in ("0.0.0.0", "::") else host
port = os.getenv("PORT") or "5000"

try:
    urllib.request.urlopen(f"http://{host}:{port}/health", timeout=2)
except Exception:
    sys.exit(1)
EOF

COPY pyproject.toml .
COPY src ./src

ENV PYTHONPATH="/app/src"
ENV PATH="/app/.venv/bin:$PATH"

HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
    CMD ["healthcheck"]

ENTRYPOINT ["python", "-m", "absranobedb.main", "--cache-dir", "/app/cache"]

# API SmartAgri (FastAPI)
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY . .

# Exécution sous un compte sans privilèges
RUN useradd --system --uid 10001 --home-dir /app smartagri && chown -R smartagri /app
USER smartagri

# PORT : fixé par l'hébergeur (Render par exemple), 8000 par défaut.
# FORWARDED_ALLOW_IPS : à définir derrière un proxy de confiance, pour que les limites de débit
# s'appliquent à l'adresse réelle du client et non à celle du proxy.
ENV PORT=8000 \
    FORWARDED_ALLOW_IPS=127.0.0.1

EXPOSE 8000

HEALTHCHECK --interval=15s --timeout=5s --start-period=20s --retries=5 \
    CMD python -c "import os, urllib.request; urllib.request.urlopen(f'http://127.0.0.1:{os.environ[\"PORT\"]}/health', timeout=4)"

# Les migrations Alembic sont appliquées au démarrage de l'application (db_setup.py).
CMD exec uvicorn main:app --host 0.0.0.0 --port "$PORT" --no-server-header \
    --proxy-headers --forwarded-allow-ips "$FORWARDED_ALLOW_IPS"

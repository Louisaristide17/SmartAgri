"""
SmartAgri – API Backend principal (FastAPI)
===========================================
Lance avec : uvicorn main:app --reload --port 8000
Swagger UI  : http://localhost:8000/docs
ReDoc       : http://localhost:8000/redoc
"""
import logging
import os
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
import uvicorn

from db_setup import upgrade_database
from seed import seed_demo
from security import SecurityMiddleware, allowed_origins, LOCAL_ORIGIN_REGEX
from routers import auth_router, parcelles_router, prediction_router, meteo_router, agribot_router, carte_router

# ─── Schéma de la base : migrations Alembic appliquées au démarrage ──
upgrade_database()

PRODUCTION = os.getenv("ENV", "dev").lower() == "production"


@asynccontextmanager
async def lifespan(_app: FastAPI):
    seed_demo()          # compte de démonstration, sauf si DEMO_ACCOUNT=false
    yield

# ─── Application FastAPI ──────────────────────────────────────────
app = FastAPI(
    title       = "SmartAgri API",
    description = (
        "API de SmartAgri : parcelles, carte agricole de la Côte d'Ivoire, "
        "météo, estimation de rendement et conseiller agricole.\n\n"
        "**Compte de démo** : `demo@smartagri.com` / `Demo1234!`"
    ),
    version     = "1.0.0",
    lifespan    = lifespan,
    # La documentation interactive n'est pas publiée en production.
    docs_url    = None if PRODUCTION else "/docs",
    redoc_url   = None if PRODUCTION else "/redoc",
    openapi_url = None if PRODUCTION else "/openapi.json",
)

# En-têtes de sécurité, taille maximale des requêtes, limite globale de débit.
# Ajouté avant CORS pour que les réponses 429 et 413 portent aussi les en-têtes CORS.
app.add_middleware(SecurityMiddleware)

# ─── CORS : seules les interfaces SmartAgri peuvent appeler l'API ──
# Liste fixée par ALLOWED_ORIGINS dans .env (par défaut, l'interface web locale sur le port 5500).
# Le jeton circule dans l'en-tête Authorization : aucun cookie n'est autorisé.
app.add_middleware(
    CORSMiddleware,
    allow_origins=allowed_origins(),
    allow_origin_regex=LOCAL_ORIGIN_REGEX,
    allow_credentials=False,
    allow_methods=["GET", "POST", "PUT", "DELETE"],
    allow_headers=["Authorization", "Content-Type"],
    max_age=600,
)


# ─── Erreurs internes : aucun détail technique renvoyé au client ──
@app.exception_handler(Exception)
async def erreur_interne(request: Request, exc: Exception):
    logging.getLogger("smartagri").exception("Erreur non gérée sur %s", request.url.path)
    return JSONResponse({"detail": "Une erreur interne est survenue."}, status_code=500)

# ─── Inclusion des routers ────────────────────────────────────────
app.include_router(auth_router.router)
app.include_router(parcelles_router.router)
app.include_router(prediction_router.router)
app.include_router(meteo_router.router)
app.include_router(agribot_router.router)
app.include_router(carte_router.router)


# ─── Routes utilitaires ───────────────────────────────────────────
@app.get("/", tags=["Health"])
def root():
    return {"message": "SmartAgri API opérationnelle", "version": "1.0.0"}


@app.get("/health", tags=["Health"])
def health():
    return {"status": "ok"}


# ─── Lancement direct ─────────────────────────────────────────────
if __name__ == "__main__":
    uvicorn.run("main:app", host="127.0.0.1", port=8000, reload=True, server_header=False)

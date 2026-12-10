"""
Protections transverses de l'API SmartAgri :
- limitation du nombre de requêtes (connexion, inscription, conseiller, API publique) ;
- en-têtes de sécurité HTTP sur toutes les réponses ;
- refus des corps de requête trop volumineux ;
- origines autorisées pour CORS.

La limitation est tenue en mémoire : elle suffit pour un serveur unique.
Pour plusieurs instances, la remplacer par un stockage partagé (Redis par exemple).
"""
import os
import re
import time
from collections import defaultdict, deque
from threading import Lock

from fastapi import HTTPException, Request
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware

MAX_BODY_BYTES = 64 * 1024   # 64 Ko : largement suffisant pour les formulaires et les questions


# ─── Limitation de débit ──────────────────────────────────────────
class RateLimiter:
    """Fenêtre glissante : au plus `limit` événements par `window` secondes et par clé."""

    def __init__(self):
        self._hits: dict[str, deque] = defaultdict(deque)
        self._lock = Lock()

    def hit(self, key: str, limit: int, window: int) -> int:
        """Enregistre un événement. Renvoie 0 si autorisé, sinon le délai d'attente en secondes."""
        now = time.monotonic()
        with self._lock:
            q = self._hits[key]
            while q and q[0] <= now - window:
                q.popleft()
            if len(q) >= limit:
                return int(q[0] + window - now) + 1
            q.append(now)
            if len(self._hits) > 50_000:          # évite une croissance sans fin de la mémoire
                for k in [k for k, v in self._hits.items() if not v][:10_000]:
                    del self._hits[k]
            return 0

    def reset(self, key: str) -> None:
        with self._lock:
            self._hits.pop(key, None)


limiter = RateLimiter()


def client_ip(request: Request) -> str:
    # Derrière un proxy de confiance, lire X-Forwarded-For ; ici on prend l'adresse directe.
    return request.client.host if request.client else "inconnu"


def enforce(key: str, limit: int, window: int, message: str) -> None:
    """Lève une erreur 429 si la limite est atteinte pour cette clé."""
    wait = limiter.hit(key, limit, window)
    if wait:
        minutes = max(1, round(wait / 60))
        raise HTTPException(
            status_code=429,
            detail=f"{message} Réessayez dans {minutes} minute{'s' if minutes > 1 else ''}.",
            headers={"Retry-After": str(wait)},
        )


# ─── Origines autorisées (CORS) ───────────────────────────────────
def allowed_origins() -> list[str]:
    raw = os.getenv("ALLOWED_ORIGINS", "http://127.0.0.1:5500,http://localhost:5500")
    return [o.strip().rstrip("/") for o in raw.split(",") if o.strip()]


# En développement, l'application Flutter web tourne sur un port local quelconque.
LOCAL_ORIGIN_REGEX = r"^http://(localhost|127\.0\.0\.1)(:\d{2,5})?$" \
    if os.getenv("ENV", "dev").lower() != "production" else None


# ─── Middleware : en-têtes, taille, limite globale ────────────────
class SecurityMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request: Request, call_next):
        # Corps trop volumineux (annoncé)
        length = request.headers.get("content-length")
        if length and length.isdigit() and int(length) > MAX_BODY_BYTES:
            return JSONResponse({"detail": "Requête trop volumineuse."}, status_code=413)

        # Limite globale par adresse : 300 requêtes par minute
        if request.url.path.startswith("/api/") and request.method != "OPTIONS":
            wait = limiter.hit(f"global:{client_ip(request)}", 300, 60)
            if wait:
                return JSONResponse({"detail": "Trop de requêtes. Patientez un instant."},
                                    status_code=429, headers={"Retry-After": str(wait)})

        response = await call_next(request)

        h = response.headers
        h.setdefault("X-Content-Type-Options", "nosniff")
        h.setdefault("X-Frame-Options", "DENY")
        h.setdefault("Referrer-Policy", "no-referrer")
        h.setdefault("Permissions-Policy", "geolocation=(), camera=(), microphone=()")
        h.setdefault("Cross-Origin-Opener-Policy", "same-origin")
        if request.url.path.startswith("/api/"):
            h.setdefault("Cache-Control", "no-store")
            h.setdefault("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
        if request.url.scheme == "https":
            h.setdefault("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
        if "server" in h:
            del h["server"]
        return response


# ─── Mot de passe : règles communes ───────────────────────────────
MOTS_DE_PASSE_COURANTS = {
    "password", "motdepasse", "12345678", "123456789", "azerty123", "qwerty123",
    "smartagri", "smartagri1", "password1", "00000000", "11111111",
}


def check_password_policy(v: str) -> str:
    if len(v) < 8:
        raise ValueError("Le mot de passe doit contenir au moins 8 caractères.")
    if len(v) > 128:
        raise ValueError("Le mot de passe est trop long (128 caractères au maximum).")
    if not re.search(r"[A-Za-zÀ-ÿ]", v) or not re.search(r"\d", v):
        raise ValueError("Le mot de passe doit contenir au moins une lettre et un chiffre.")
    if v.lower() in MOTS_DE_PASSE_COURANTS:
        raise ValueError("Ce mot de passe est trop courant. Choisissez-en un autre.")
    return v

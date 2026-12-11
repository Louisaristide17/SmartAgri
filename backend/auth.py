"""
Gestion de l'authentification JWT.
- Hashage des mots de passe avec bcrypt (directement, sans passlib)
- Création et vérification des tokens JWT

Note : passlib a un bug de compatibilité avec Python 3.14+.
       On utilise le module bcrypt directement.
"""
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Optional
import os
import secrets
import bcrypt

from jose import JWTError, jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session

from database import get_db
from models import User
from schemas import TokenData

# ─── Configuration ───────────────────────────────────────────────
def _load_secret_key() -> str:
    """
    Clé de signature des jetons.
    Une clé absente, trop courte ou laissée à sa valeur d'exemple n'est jamais utilisée :
    une clé aléatoire est alors générée et conservée dans le fichier .secret_key (hors dépôt).
    """
    key = os.getenv("SECRET_KEY", "").strip()
    faible = (len(key) < 32 or any(m in key.lower() for m in ("change", "remplacer", "secret-key", "exemple")))
    if not faible:
        return key
    fichier = Path(__file__).with_name(".secret_key")
    if fichier.exists() and len(fichier.read_text().strip()) >= 32:
        return fichier.read_text().strip()
    key = secrets.token_urlsafe(48)
    try:
        fichier.write_text(key)
        print("SECRET_KEY absente ou trop faible : une clé aléatoire a été générée dans backend/.secret_key")
    except OSError:
        # Système de fichiers en lecture seule (hébergement sans serveur) : clé gardée en mémoire,
        # les sessions ne survivent pas à un redémarrage. Définir SECRET_KEY dans ce cas.
        print("SECRET_KEY absente : clé temporaire en mémoire. Définissez SECRET_KEY.")
    return key


SECRET_KEY    = _load_secret_key()
ALGORITHM     = "HS256"
# Durée de session : 8 heures par défaut, 24 heures au maximum
ACCESS_TOKEN_EXPIRE_MINUTES = min(int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "480")), 1440)

# ─── OAuth2 scheme ────────────────────────────────────────────────
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/api/auth/login")


# ─── Fonctions de hashage (bcrypt direct) ────────────────────────
def hash_password(plain: str) -> str:
    """Hashe le mot de passe avec bcrypt."""
    pwd_bytes = plain.encode("utf-8")[:72]   # bcrypt limite à 72 octets
    hashed = bcrypt.hashpw(pwd_bytes, bcrypt.gensalt())
    return hashed.decode("utf-8")


# Empreinte factice : la vérification prend le même temps qu'un compte existe ou non,
# ce qui empêche de deviner les adresses inscrites en mesurant le temps de réponse.
DUMMY_HASH = bcrypt.hashpw(b"smartagri-compte-inexistant", bcrypt.gensalt()).decode("utf-8")


def verify_password(plain: str, hashed: str) -> bool:
    """Vérifie un mot de passe contre son hash bcrypt."""
    try:
        pwd_bytes    = plain.encode("utf-8")[:72]
        hashed_bytes = hashed.encode("utf-8")
        return bcrypt.checkpw(pwd_bytes, hashed_bytes)
    except Exception:
        return False


# ─── Fonctions JWT ────────────────────────────────────────────────
def create_access_token(data: dict, expires_delta: Optional[timedelta] = None) -> str:
    to_encode = data.copy()
    now = datetime.now(timezone.utc)
    expire = now + (expires_delta or timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES))
    to_encode.update({"exp": expire, "iat": now, "type": "access"})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)


def decode_token(token: str) -> TokenData:
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Token invalide ou expiré.",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload  = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM],
                              options={"require_exp": True, "require_sub": True})
        user_id = payload.get("sub")
        if user_id is None or payload.get("type") != "access" or not str(user_id).isdigit():
            raise credentials_exception
        return TokenData(user_id=int(user_id))
    except (JWTError, ValueError, TypeError):
        raise credentials_exception


# ─── Dépendance : utilisateur courant ─────────────────────────────
def get_current_user(
    token: str = Depends(oauth2_scheme),
    db:    Session = Depends(get_db)
) -> User:
    token_data = decode_token(token)
    user = db.query(User).filter(User.id == token_data.user_id).first()
    if user is None or not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Utilisateur introuvable ou inactif.",
        )
    return user

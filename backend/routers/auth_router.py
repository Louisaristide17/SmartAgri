"""
Routes d'authentification : inscription, connexion, profil.
"""
from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy import func
from sqlalchemy.orm import Session

from database import get_db
from models import User
from schemas import UserCreate, UserLogin, UserOut, UserUpdate, TokenOut
from auth import hash_password, verify_password, create_access_token, get_current_user, DUMMY_HASH
from security import client_ip, enforce, limiter

router = APIRouter(prefix="/api/auth", tags=["Authentification"])

MSG_ECHEC = "Email ou mot de passe incorrect."


@router.post("/register", response_model=TokenOut, status_code=201,
             summary="Créer un compte")
def register(payload: UserCreate, request: Request, db: Session = Depends(get_db)):
    # 5 créations de compte par heure et par adresse
    enforce(f"register:{client_ip(request)}", 5, 3600, "Trop de créations de compte depuis cet appareil.")

    if db.query(User).filter(func.lower(User.email) == payload.email).first():
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Un compte avec cet email existe déjà."
        )

    user = User(
        firstname  = payload.firstname,
        lastname   = payload.lastname,
        email      = payload.email,
        phone      = payload.phone,
        role       = payload.role,
        hashed_pwd = hash_password(payload.password),
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    token = create_access_token({"sub": str(user.id)})
    return TokenOut(access_token=token, user=UserOut.model_validate(user))


@router.post("/login", response_model=TokenOut, summary="Se connecter")
def login(payload: UserLogin, request: Request, db: Session = Depends(get_db)):
    ip = client_ip(request)
    # Anti force brute : 5 essais par 15 minutes pour un même compte et une même adresse,
    # 20 essais par 15 minutes depuis une même adresse, tous comptes confondus.
    cle_compte = f"login:{ip}:{payload.email}"
    enforce(cle_compte, 5, 900, "Trop de tentatives de connexion.")
    enforce(f"login-ip:{ip}", 20, 900, "Trop de tentatives de connexion.")

    user = db.query(User).filter(func.lower(User.email) == payload.email).first()
    # Toujours vérifier une empreinte, même si le compte n'existe pas (temps de réponse identique).
    ok = verify_password(payload.password, user.hashed_pwd if user else DUMMY_HASH)
    if not user or not ok:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail=MSG_ECHEC)
    if not user.is_active:
        raise HTTPException(status_code=403, detail="Compte désactivé.")

    limiter.reset(cle_compte)
    token = create_access_token({"sub": str(user.id)})
    return TokenOut(access_token=token, user=UserOut.model_validate(user))


@router.get("/me", response_model=UserOut, summary="Mon profil")
def me(current_user: User = Depends(get_current_user)):
    return current_user


@router.put("/me", response_model=UserOut, summary="Modifier mon profil")
def update_me(
    payload: UserUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    for field, value in payload.model_dump(exclude_unset=True).items():
        if field in ("firstname", "lastname") and not value:
            continue
        setattr(current_user, field, value)
    db.commit()
    db.refresh(current_user)
    return current_user

"""
Schémas Pydantic — validation des données entrantes et sortantes de l'API.
"""
from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator
from typing import Optional, List
from datetime import datetime
import re

from security import check_password_policy

# Texte libre : on refuse les caractères de contrôle et les balises HTML.
_CTRL = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")
_TAG = re.compile(r"</?[a-zA-Z!]")


def clean_text(v: Optional[str], champ: str, multiligne: bool = False) -> Optional[str]:
    if v is None:
        return v
    v = _CTRL.sub("", v).strip()
    if not multiligne:
        v = re.sub(r"\s+", " ", v)
    if _TAG.search(v):
        raise ValueError(f"{champ} : les balises HTML ne sont pas acceptées.")
    return v


class StrictModel(BaseModel):
    """Refuse les champs inconnus (pas d'attribution de champs non prévus)."""
    model_config = ConfigDict(extra="forbid")


# ─────────────────────────────────────────
#  AUTH
# ─────────────────────────────────────────

class UserCreate(StrictModel):
    firstname: str = Field(min_length=1, max_length=100)
    lastname:  str = Field(min_length=1, max_length=100)
    email:     EmailStr = Field(max_length=255)
    password:  str = Field(max_length=128)
    phone:     Optional[str] = Field(default=None, max_length=30)
    role:      Optional[str] = "agriculteur"

    @field_validator("firstname", "lastname")
    @classmethod
    def nom_valide(cls, v):
        v = clean_text(v, "Nom")
        if not v or not re.fullmatch(r"[A-Za-zÀ-ÿ' .-]{1,100}", v):
            raise ValueError("Le nom et le prénom ne peuvent contenir que des lettres, espaces, apostrophes et tirets.")
        return v

    @field_validator("phone")
    @classmethod
    def phone_valide(cls, v):
        if v in (None, ""):
            return None
        if not re.fullmatch(r"\+?[0-9 ().-]{6,30}", v.strip()):
            raise ValueError("Numéro de téléphone invalide.")
        return v.strip()

    @field_validator("email")
    @classmethod
    def email_minuscule(cls, v):
        return v.lower()

    @field_validator("password")
    @classmethod
    def password_strength(cls, v):
        return check_password_policy(v)

    @field_validator("role")
    @classmethod
    def role_valid(cls, v):
        allowed = {"agriculteur", "cooperative", "conseiller", "chercheur"}
        if v not in allowed:
            raise ValueError(f"Rôle invalide. Valeurs acceptées : {allowed}")
        return v


class UserLogin(StrictModel):
    email:    EmailStr = Field(max_length=255)
    password: str = Field(min_length=1, max_length=128)

    @field_validator("email")
    @classmethod
    def email_minuscule(cls, v):
        return v.lower()


class UserUpdate(StrictModel):
    firstname: Optional[str] = Field(default=None, min_length=1, max_length=100)
    lastname:  Optional[str] = Field(default=None, min_length=1, max_length=100)
    phone:     Optional[str] = Field(default=None, max_length=30)

    @field_validator("firstname", "lastname")
    @classmethod
    def nom_valide(cls, v):
        return None if v is None else UserCreate.nom_valide(v)

    @field_validator("phone")
    @classmethod
    def phone_valide(cls, v):
        return UserCreate.phone_valide(v)


class UserOut(BaseModel):
    id:         int
    firstname:  str
    lastname:   str
    email:      str
    phone:      Optional[str]
    role:       str
    is_active:  bool
    created_at: datetime

    model_config = {"from_attributes": True}


class TokenOut(BaseModel):
    access_token:  str
    token_type:    str = "bearer"
    user:          UserOut


class TokenData(BaseModel):
    user_id: Optional[int] = None


# ─────────────────────────────────────────
#  PARCELLES
# ─────────────────────────────────────────

CULTURES = {
    "mais", "riz", "arachide", "sorgho", "mil", "coton", "manioc", "igname",
    "cacao", "cafe", "anacarde", "hevea", "banane", "maraichage", "niebe",
}



TYPES_SOL = {"sableux", "argileux", "limoneux", "lateritique"}
STATUTS = {"active", "en_repos", "recoltee"}


class _ParcelleChecks(StrictModel):
    """Contrôles partagés par la création et la modification d'une parcelle."""

    @field_validator("nom", "ville", check_fields=False)
    @classmethod
    def texte_court(cls, v):
        return clean_text(v, "Texte")

    @field_validator("description", check_fields=False)
    @classmethod
    def texte_long(cls, v):
        return clean_text(v, "Notes", multiligne=True)

    @field_validator("statut", check_fields=False)
    @classmethod
    def statut_valid(cls, v):
        if v is not None and v not in STATUTS:
            raise ValueError(f"Statut invalide. Valeurs : {sorted(STATUTS)}")
        return v


class ParcelleCreate(_ParcelleChecks):
    nom:        str = Field(min_length=1, max_length=150)
    superficie: float = Field(gt=0, le=100_000)
    type_sol:   str
    culture:    str
    latitude:   Optional[float] = Field(default=None, ge=-90, le=90)
    longitude:  Optional[float] = Field(default=None, ge=-180, le=180)
    ville:      Optional[str]   = Field(default=None, max_length=100)
    region:     Optional[str]   = Field(default=None, max_length=30)
    statut:     Optional[str]   = "active"
    description: Optional[str] = Field(default=None, max_length=2000)

    @field_validator("type_sol")
    @classmethod
    def sol_valid(cls, v):
        if v not in TYPES_SOL:
            raise ValueError(f"Type de sol invalide. Valeurs : {sorted(TYPES_SOL)}")
        return v

    @field_validator("culture")
    @classmethod
    def culture_valid(cls, v):
        if v not in CULTURES:
            raise ValueError(f"Culture invalide. Valeurs : {sorted(CULTURES)}")
        return v

    @field_validator("region")
    @classmethod
    def region_valid(cls, v):
        from agro_regions import REGIONS
        if v is not None and v not in REGIONS:
            raise ValueError(f"Région inconnue. Valeurs : {sorted(REGIONS)}")
        return v

    @field_validator("superficie")
    @classmethod
    def superficie_positive(cls, v):
        if v <= 0:
            raise ValueError("La superficie doit être positive.")
        return v


class ParcelleUpdate(_ParcelleChecks):
    nom:         Optional[str]   = Field(default=None, min_length=1, max_length=150)
    superficie:  Optional[float] = Field(default=None, gt=0, le=100_000)
    type_sol:    Optional[str]   = None
    culture:     Optional[str]   = None
    latitude:    Optional[float] = Field(default=None, ge=-90, le=90)
    longitude:   Optional[float] = Field(default=None, ge=-180, le=180)
    ville:       Optional[str]   = Field(default=None, max_length=100)
    region:      Optional[str]   = Field(default=None, max_length=30)
    statut:      Optional[str]   = None
    description: Optional[str]   = Field(default=None, max_length=2000)

    @field_validator("type_sol")
    @classmethod
    def sol_valid(cls, v):
        if v is not None and v not in TYPES_SOL:
            raise ValueError(f"Type de sol invalide. Valeurs : {sorted(TYPES_SOL)}")
        return v

    @field_validator("culture")
    @classmethod
    def culture_valid(cls, v):
        if v is not None and v not in CULTURES:
            raise ValueError(f"Culture invalide. Valeurs : {sorted(CULTURES)}")
        return v


    @field_validator("region")
    @classmethod
    def region_valid(cls, v):
        from agro_regions import REGIONS
        if v is not None and v not in REGIONS:
            raise ValueError(f"Région inconnue. Valeurs : {sorted(REGIONS)}")
        return v


class ParcelleOut(BaseModel):
    id:          int
    nom:         str
    superficie:  float
    type_sol:    str
    culture:     str
    latitude:    Optional[float]
    longitude:   Optional[float]
    ville:       Optional[str]
    region:      Optional[str] = None
    statut:      str
    description: Optional[str]
    created_at:  datetime

    model_config = {"from_attributes": True}


# ─────────────────────────────────────────
#  PRÉDICTIONS
# ─────────────────────────────────────────

class PredictionInput(StrictModel):
    culture:      str
    pluviometrie: float   # mm
    temperature:  float   # °C
    engrais_kg:   float = Field(ge=0, le=2000)      # kg/ha
    superficie:   float = Field(gt=0, le=100_000)   # ha
    type_sol:     str
    parcelle_id:  Optional[int] = Field(default=None, gt=0)

    @field_validator("culture")
    @classmethod
    def culture_valid(cls, v):
        if v not in CULTURES:
            raise ValueError(f"Culture invalide. Valeurs : {sorted(CULTURES)}")
        return v

    @field_validator("type_sol")
    @classmethod
    def sol_valid(cls, v):
        if v not in TYPES_SOL:
            raise ValueError(f"Type de sol invalide. Valeurs : {sorted(TYPES_SOL)}")
        return v

    @field_validator("pluviometrie")
    @classmethod
    def pluv_range(cls, v):
        if not (0 <= v <= 3000):
            raise ValueError("Pluviométrie hors plage (0-3000 mm).")
        return v

    @field_validator("temperature")
    @classmethod
    def temp_range(cls, v):
        if not (-10 <= v <= 55):
            raise ValueError("Température hors plage (-10 à 55°C).")
        return v


class PredictionOut(BaseModel):
    id:               int
    culture:          str
    pluviometrie:     float
    temperature:      float
    engrais_kg:       float
    superficie:       float
    type_sol:         str
    rendement_predit: float
    confiance:        Optional[float]
    created_at:       datetime

    model_config = {"from_attributes": True}


# ─────────────────────────────────────────
#  AGRIBOT
# ─────────────────────────────────────────

class MessageIn(StrictModel):
    content: str
    region:  Optional[str] = Field(default=None, max_length=30)   # identifiant de district, ex. "vallee"
    periode: Optional[int] = Field(default=None, ge=0, le=3)      # 0 à 3 ; par défaut, la période en cours

    @field_validator("content")
    @classmethod
    def not_empty(cls, v):
        v = _CTRL.sub("", v).strip()
        if not v:
            raise ValueError("Le message ne peut pas être vide.")
        if len(v) > 1000:
            raise ValueError("Message trop long (1000 caractères au maximum).")
        return v


class MessageOut(BaseModel):
    role:       str
    content:    str
    created_at: datetime

    model_config = {"from_attributes": True}


# ─────────────────────────────────────────
#  MÉTÉO
# ─────────────────────────────────────────

class MeteoOut(BaseModel):
    ville:       str
    temperature: float
    ressenti:    float
    humidite:    int
    description: str
    icone:       str
    vent:        float
    pression:    int


class ParcelleProche(ParcelleOut):
    """Parcelle renvoyée par une recherche de proximité, avec sa distance au point demandé."""
    distance_km: float

"""
Parcelles agricoles : création, consultation, modification, suppression,
recherche de proximité et export GeoJSON.
"""
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from typing import List

from database import get_db
from geo import parcelles_geojson, parcelles_proches
from models import Parcelle, User
from schemas import ParcelleCreate, ParcelleUpdate, ParcelleOut, ParcelleProche
from auth import get_current_user

router = APIRouter(prefix="/api/parcelles", tags=["Parcelles"])


@router.get("/", response_model=List[ParcelleOut], summary="Mes parcelles")
def list_parcelles(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    return db.query(Parcelle).filter(Parcelle.user_id == current_user.id).all()


@router.post("/", response_model=ParcelleOut, status_code=201,
             summary="Créer une parcelle")
def create_parcelle(
    payload: ParcelleCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    parcelle = Parcelle(**payload.model_dump(), user_id=current_user.id)
    db.add(parcelle)
    db.commit()
    db.refresh(parcelle)
    return parcelle


@router.get("/proximite", response_model=List[ParcelleProche],
            summary="Mes parcelles autour d'un point")
def parcelles_autour(
    lat: float = Query(..., ge=-90, le=90, description="Latitude du point (WGS 84)"),
    lon: float = Query(..., ge=-180, le=180, description="Longitude du point (WGS 84)"),
    rayon_km: float = Query(10, gt=0, le=500, description="Rayon de recherche en kilomètres"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    resultats = parcelles_proches(db, current_user.id, lat, lon, rayon_km)
    return [ParcelleProche(**ParcelleOut.model_validate(p).model_dump(), distance_km=round(km, 3))
            for p, km in resultats]


@router.get("/geojson", summary="Mes parcelles au format GeoJSON")
def parcelles_carte(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    return parcelles_geojson(db, current_user.id)


@router.get("/{parcelle_id}", response_model=ParcelleOut, summary="Détail d'une parcelle")
def get_parcelle(
    parcelle_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    parcelle = db.query(Parcelle).filter(
        Parcelle.id == parcelle_id,
        Parcelle.user_id == current_user.id
    ).first()
    if not parcelle:
        raise HTTPException(status_code=404, detail="Parcelle introuvable.")
    return parcelle


@router.put("/{parcelle_id}", response_model=ParcelleOut, summary="Modifier une parcelle")
def update_parcelle(
    parcelle_id: int,
    payload: ParcelleUpdate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    parcelle = db.query(Parcelle).filter(
        Parcelle.id == parcelle_id,
        Parcelle.user_id == current_user.id
    ).first()
    if not parcelle:
        raise HTTPException(status_code=404, detail="Parcelle introuvable.")

    for field, value in payload.model_dump(exclude_none=True).items():
        setattr(parcelle, field, value)
    db.commit()
    db.refresh(parcelle)
    return parcelle


@router.delete("/{parcelle_id}", status_code=204, summary="Supprimer une parcelle")
def delete_parcelle(
    parcelle_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    parcelle = db.query(Parcelle).filter(
        Parcelle.id == parcelle_id,
        Parcelle.user_id == current_user.id
    ).first()
    if not parcelle:
        raise HTTPException(status_code=404, detail="Parcelle introuvable.")
    db.delete(parcelle)
    db.commit()

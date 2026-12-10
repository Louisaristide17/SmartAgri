"""
Requêtes géographiques sur les parcelles.

Sous PostgreSQL, les calculs sont confiés à PostGIS (colonne parcelles.geom, index GiST) :
distances géodésiques exactes et filtrage par index. Sous SQLite, la même interface
calcule les distances en Python (formule de haversine), ce qui suffit pour un usage local.
"""
import json
import math
from typing import List, Tuple

from sqlalchemy import text
from sqlalchemy.orm import Session

from database import spatial_enabled
from models import Parcelle

RAYON_TERRE_KM = 6371.0088


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * RAYON_TERRE_KM * math.asin(math.sqrt(a))


def parcelles_proches(db: Session, user_id: int, lat: float, lon: float,
                      rayon_km: float) -> List[Tuple[Parcelle, float]]:
    """Parcelles du compte situées à moins de rayon_km du point, de la plus proche à la plus éloignée."""
    if spatial_enabled():
        lignes = db.execute(
            text("""
                SELECT id,
                       ST_Distance(geom::geography, ST_SetSRID(ST_MakePoint(:lon, :lat), 4326)::geography) / 1000.0 AS km
                FROM parcelles
                WHERE user_id = :uid
                  AND geom IS NOT NULL
                  AND ST_DWithin(geom::geography, ST_SetSRID(ST_MakePoint(:lon, :lat), 4326)::geography, :rayon)
                ORDER BY km
            """),
            {"uid": user_id, "lat": lat, "lon": lon, "rayon": rayon_km * 1000.0},
        ).all()
        if not lignes:
            return []
        par_id = {p.id: p for p in db.query(Parcelle).filter(Parcelle.id.in_([l.id for l in lignes]))}
        return [(par_id[l.id], float(l.km)) for l in lignes]

    resultats = []
    for p in db.query(Parcelle).filter(Parcelle.user_id == user_id,
                                       Parcelle.latitude.isnot(None),
                                       Parcelle.longitude.isnot(None)):
        km = haversine_km(lat, lon, p.latitude, p.longitude)
        if km <= rayon_km:
            resultats.append((p, km))
    return sorted(resultats, key=lambda r: r[1])


def _feature(p: Parcelle, geometrie: dict) -> dict:
    return {
        "type": "Feature",
        "id": p.id,
        "geometry": geometrie,
        "properties": {
            "nom": p.nom, "culture": p.culture, "type_sol": p.type_sol,
            "superficie": p.superficie, "statut": p.statut,
            "ville": p.ville, "region": p.region,
        },
    }


def parcelles_geojson(db: Session, user_id: int) -> dict:
    """Parcelles géolocalisées du compte au format GeoJSON (RFC 7946)."""
    parcelles = (db.query(Parcelle)
                 .filter(Parcelle.user_id == user_id,
                         Parcelle.latitude.isnot(None),
                         Parcelle.longitude.isnot(None))
                 .order_by(Parcelle.id).all())
    if spatial_enabled() and parcelles:
        geometries = dict(db.execute(
            text("SELECT id, ST_AsGeoJSON(geom, 6) FROM parcelles WHERE user_id = :uid AND geom IS NOT NULL"),
            {"uid": user_id},
        ).all())
        features = [_feature(p, json.loads(geometries[p.id])) for p in parcelles if p.id in geometries]
    else:
        features = [_feature(p, {"type": "Point", "coordinates": [p.longitude, p.latitude]})
                    for p in parcelles]
    return {"type": "FeatureCollection", "features": features}

"""
Tests des fonctions géographiques et des migrations.

    pytest tests/test_geo.py

Sans DATABASE_URL, une base SQLite temporaire est utilisée.
Avec une base PostgreSQL, les contrôles propres à PostGIS sont exécutés en plus.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.environ.setdefault("DATABASE_URL", "sqlite:///./test_geo.db")
os.environ.pop("GROQ_API_KEY", None)

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import inspect, text

import main
from database import engine, spatial_enabled
from geo import haversine_km

POSTGIS = pytest.mark.skipif(not spatial_enabled(), reason="PostgreSQL et PostGIS requis")


@pytest.fixture(scope="module")
def client():
    with TestClient(main.app, base_url="http://127.0.0.1:8000") as c:
        yield c


@pytest.fixture(scope="module")
def headers(client):
    r = client.post("/api/auth/login", json={"email": "demo@smartagri.com", "password": "Demo1234!"})
    assert r.status_code == 200
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def test_haversine_distance_connue():
    # Abidjan - Bouaké : environ 280 km à vol d'oiseau
    assert 275 < haversine_km(5.36, -4.01, 7.69, -5.03) < 290


def test_migrations_appliquees():
    with engine.connect() as conn:
        assert conn.execute(text("SELECT version_num FROM alembic_version")).scalar() == "0002"
        tables = set(inspect(conn).get_table_names())
    assert {"users", "parcelles", "predictions", "conversations"} <= tables


def test_proximite_ordonnee_et_filtree(client, headers):
    r = client.get("/api/parcelles/proximite", params={"lat": 7.70, "lon": -5.00, "rayon_km": 20}, headers=headers)
    assert r.status_code == 200
    noms = [p["nom"] for p in r.json()]
    distances = [p["distance_km"] for p in r.json()]
    assert set(noms) == {"Kossi Nord", "Bas-fond Sud", "Plateau Est"}   # Toumodi est à plus de 100 km
    assert distances == sorted(distances)
    assert all(0 < d <= 20 for d in distances)


def test_proximite_large_rayon(client, headers):
    r = client.get("/api/parcelles/proximite", params={"lat": 7.70, "lon": -5.00, "rayon_km": 200}, headers=headers)
    assert [p["nom"] for p in r.json()][-1] == "Champ de Toumodi"


def test_proximite_parametres_invalides(client, headers):
    for params in ({"lat": 95, "lon": 0}, {"lat": 7, "lon": -5, "rayon_km": 0}, {"lat": 7, "lon": -5, "rayon_km": 10_000}):
        assert client.get("/api/parcelles/proximite", params=params, headers=headers).status_code == 422


def test_proximite_exige_connexion(client):
    assert client.get("/api/parcelles/proximite", params={"lat": 7, "lon": -5}).status_code == 401
    assert client.get("/api/parcelles/geojson").status_code == 401


def test_geojson(client, headers):
    r = client.get("/api/parcelles/geojson", headers=headers)
    assert r.status_code == 200
    fc = r.json()
    assert fc["type"] == "FeatureCollection"
    kossi = next(f for f in fc["features"] if f["properties"]["nom"] == "Kossi Nord")
    assert kossi["geometry"]["type"] == "Point"
    assert kossi["geometry"]["coordinates"] == pytest.approx([-5.07, 7.74])


@POSTGIS
def test_colonne_geom_calculee_par_postgis(client, headers):
    r = client.post("/api/parcelles/", headers=headers, json={
        "nom": "Parcelle test geo", "superficie": 1, "type_sol": "argileux",
        "culture": "mais", "latitude": 6.82, "longitude": -5.28})
    assert r.status_code == 201
    pid = r.json()["id"]
    with engine.connect() as conn:
        wkt = conn.execute(text("SELECT ST_AsText(geom) FROM parcelles WHERE id = :id"), {"id": pid}).scalar()
    assert wkt == "POINT(-5.28 6.82)"
    # La géométrie suit les coordonnées sans intervention de l'application.
    client.put(f"/api/parcelles/{pid}", headers=headers, json={"latitude": 6.90})
    with engine.connect() as conn:
        y = conn.execute(text("SELECT ST_Y(geom) FROM parcelles WHERE id = :id"), {"id": pid}).scalar()
    assert y == pytest.approx(6.90)
    assert client.delete(f"/api/parcelles/{pid}", headers=headers).status_code == 204


@POSTGIS
def test_index_spatial_present():
    with engine.connect() as conn:
        index = conn.execute(text(
            "SELECT indexdef FROM pg_indexes WHERE tablename = 'parcelles' AND indexname = 'ix_parcelles_geom'"
        )).scalar()
    assert index is not None and "gist" in index.lower()

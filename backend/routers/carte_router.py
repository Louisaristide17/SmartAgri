"""
Route Carte agricole : régions de Côte d'Ivoire, saisons, sols, cultures
possibles et météo réelle du jour avec un verdict « semer ou pas ».

Météo : Open-Meteo (https://open-meteo.com), gratuit et sans clé.
Les réponses météo sont gardées en cache 30 minutes pour limiter les appels.
"""
import time
from datetime import date

import httpx
from fastapi import APIRouter, HTTPException, Query

from agro_regions import (
    ETATS_SAISON, PERIODES, REGIONS, SOLS, ZONES,
    cultures_possibles, periode_courante, verdict_semis,
)

router = APIRouter(prefix="/api/carte", tags=["Carte agricole"])

OPEN_METEO_URL = "https://api.open-meteo.com/v1/forecast"
CACHE_TTL_S = 30 * 60
_cache: dict[str, tuple[float, list[dict]]] = {}


def _infos_region(key: str, periode: int) -> dict:
    r = REGIONS[key]
    z = ZONES[r["zone"]]
    s = SOLS[r["sol"]]
    etat = z["etat_periode"][periode]
    return {
        "id": key,
        "nom": r["nom"],
        "chef_lieu": r["chef_lieu"],
        "latitude": r["lat"],
        "longitude": r["lon"],
        "pluie_annuelle": r["pluie_annuelle"],
        "zone": {"code": r["zone"], "nom": z["nom"], "description": z["description"]},
        "sol": {"code": r["sol"], "nom": s["nom"], "court": s["court"], "description": s["description"]},
        "periode": {
            "code": periode,
            "libelle": PERIODES[periode]["libelle"],
            "saison": z["periodes"][periode],
            "etat": etat,
            "etat_libelle": ETATS_SAISON[etat],
        },
        "cultures_possibles": cultures_possibles(key, periode),
    }


async def _fetch_meteo(keys: list[str]) -> list[dict]:
    """Un seul appel Open-Meteo pour plusieurs régions (coordonnées multiples)."""
    cache_key = ",".join(keys)
    hit = _cache.get(cache_key)
    if hit and time.time() - hit[0] < CACHE_TTL_S:
        return hit[1]

    params = {
        "latitude": ",".join(str(REGIONS[k]["lat"]) for k in keys),
        "longitude": ",".join(str(REGIONS[k]["lon"]) for k in keys),
        "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,"
                 "precipitation_probability_max,et0_fao_evapotranspiration",
        "hourly": "soil_moisture_3_to_9cm,relative_humidity_2m",
        "past_days": 7,
        "forecast_days": 7,
        "timezone": "Africa/Abidjan",
    }
    async with httpx.AsyncClient(timeout=10) as client:
        resp = await client.get(OPEN_METEO_URL, params=params)
    resp.raise_for_status()
    data = resp.json()
    results = data if isinstance(data, list) else [data]
    _cache[cache_key] = (time.time(), results)
    return results


def _moyenne_du_jour(hourly: dict, champ: str, jour: str) -> float | None:
    valeurs = [v for t, v in zip(hourly.get("time", []), hourly.get(champ, []))
               if t.startswith(jour) and v is not None]
    return sum(valeurs) / len(valeurs) if valeurs else None


def _synthese_meteo(key: str, payload: dict) -> dict:
    """Transforme la réponse Open-Meteo en météo du jour, prévisions et verdict."""
    daily = payload["daily"]
    hourly = payload.get("hourly", {})
    jours = daily["time"]
    aujourd_hui = date.today().isoformat()
    i = jours.index(aujourd_hui) if aujourd_hui in jours else min(7, len(jours) - 1)

    pluies = [p or 0.0 for p in daily["precipitation_sum"]]
    pluie_7j_passes = sum(pluies[max(0, i - 7):i])
    pluie_7j_prevus = sum(pluies[i:i + 7])
    sol = _moyenne_du_jour(hourly, "soil_moisture_3_to_9cm", jours[i])
    sol_pct = round(sol * 100, 1) if sol is not None else None
    humidite_air = _moyenne_du_jour(hourly, "relative_humidity_2m", jours[i])
    tmax = daily["temperature_2m_max"][i]

    previsions = []
    for j in range(i, min(i + 7, len(jours))):
        sol_j = _moyenne_du_jour(hourly, "soil_moisture_3_to_9cm", jours[j])
        previsions.append({
            "date": jours[j],
            "temperature_max": daily["temperature_2m_max"][j],
            "temperature_min": daily["temperature_2m_min"][j],
            "pluie_mm": round(pluies[j], 1),
            "probabilite_pluie": daily.get("precipitation_probability_max", [None] * len(jours))[j],
            "evapotranspiration_mm": daily.get("et0_fao_evapotranspiration", [None] * len(jours))[j],
            "humidite_sol_pct": round(sol_j * 100, 1) if sol_j is not None else None,
            "code_meteo": daily.get("weather_code", [None] * len(jours))[j],
        })

    return {
        "date": jours[i],
        "temperature_max": tmax,
        "temperature_min": daily["temperature_2m_min"][i],
        "pluie_du_jour_mm": round(pluies[i], 1),
        "pluie_7j_passes_mm": round(pluie_7j_passes, 1),
        "pluie_7j_prevus_mm": round(pluie_7j_prevus, 1),
        "humidite_sol_pct": sol_pct,
        "humidite_air_pct": round(humidite_air) if humidite_air is not None else None,
        "verdict": verdict_semis(REGIONS[key]["sol"], sol_pct, pluie_7j_prevus, tmax),
        "previsions": previsions,
        "source": "Open-Meteo",
    }


async def meteo_regions(keys: list[str]) -> dict[str, dict]:
    """Météo synthétisée pour une liste de régions. Utilisée aussi par le conseiller."""
    payloads = await _fetch_meteo(keys)
    return {k: _synthese_meteo(k, p) for k, p in zip(keys, payloads)}


@router.get("/regions", summary="Régions, saisons, sols et cultures possibles")
def liste_regions(periode: int | None = Query(None, ge=0, le=3,
                  description="0 : mars-juin, 1 : juillet-août, 2 : septembre-novembre, 3 : décembre-février. Par défaut, la période en cours.")):
    p = periode_courante() if periode is None else periode
    return {
        "periode": PERIODES[p],
        "periodes": PERIODES,
        "regions": [_infos_region(k, p) for k in REGIONS],
    }


@router.get("/meteo", summary="Météo du jour et verdict de semis pour les 12 régions")
async def meteo_toutes_regions():
    keys = list(REGIONS)
    try:
        meteo = await meteo_regions(keys)
    except httpx.HTTPError as exc:
        raise HTTPException(status_code=503, detail="Service météo momentanément indisponible.")
    return {
        "periode": PERIODES[periode_courante()],
        "regions": [
            {"id": k, "nom": REGIONS[k]["nom"], "chef_lieu": REGIONS[k]["chef_lieu"],
             **{c: v for c, v in meteo[k].items() if c != "previsions"}}
            for k in keys
        ],
    }


@router.get("/regions/{region_id}", summary="Fiche complète d'une région avec météo réelle")
async def fiche_region(region_id: str, periode: int | None = Query(None, ge=0, le=3)):
    if region_id not in REGIONS:
        raise HTTPException(status_code=404, detail="Région inconnue.")
    p = periode_courante() if periode is None else periode
    fiche = _infos_region(region_id, p)
    fiche["calendrier"] = ZONES[REGIONS[region_id]["zone"]]["calendrier"]
    fiche["pluie_normale_mm"] = ZONES[REGIONS[region_id]["zone"]]["pluie_normale_mm"]
    fiche["saisons_par_mois"] = [
        {"mois": i + 1, "etat": e, "libelle": ETATS_SAISON[e]}
        for i, e in enumerate(ZONES[REGIONS[region_id]["zone"]]["mois"])
    ]
    try:
        fiche["meteo"] = (await meteo_regions([region_id]))[region_id]
    except httpx.HTTPError:
        fiche["meteo"] = None
    return fiche

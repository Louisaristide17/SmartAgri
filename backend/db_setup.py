"""
Mise à jour du schéma au démarrage du serveur.

Applique les migrations Alembic en attente. Une base créée par une version antérieure
de SmartAgri (tables présentes, sans historique Alembic) est d'abord rattachée à la
première migration, puis mise à jour normalement : aucune donnée n'est perdue.
"""
import logging
from pathlib import Path

from alembic import command
from alembic.config import Config
from sqlalchemy import inspect, text

from database import engine

log = logging.getLogger("smartagri")
BACKEND_DIR = Path(__file__).resolve().parent


def _config(connection) -> Config:
    cfg = Config(str(BACKEND_DIR / "alembic.ini"))
    cfg.set_main_option("script_location", str(BACKEND_DIR / "migrations"))
    cfg.attributes["connection"] = connection
    cfg.attributes["embedded"] = True
    return cfg


def _base_anterieure(connection) -> bool:
    tables = set(inspect(connection).get_table_names())
    return "users" in tables and "alembic_version" not in tables


def upgrade_database() -> None:
    with engine.begin() as connection:
        if _base_anterieure(connection):
            # Les toutes premières bases n'avaient pas la colonne region.
            colonnes = {c["name"] for c in inspect(connection).get_columns("parcelles")}
            if "region" not in colonnes:
                connection.execute(text("ALTER TABLE parcelles ADD COLUMN region VARCHAR(30)"))
            command.stamp(_config(connection), "0001")
            log.info("Base existante rattachée aux migrations (révision 0001).")
        command.upgrade(_config(connection), "head")

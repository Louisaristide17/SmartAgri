"""Environnement Alembic : utilise la connexion et les modèles de l'application."""
from logging.config import fileConfig

from alembic import context

from database import Base, engine
import models  # noqa: F401  (enregistre les tables dans Base.metadata)

config = context.config

# Appelé depuis la ligne de commande : journalisation définie dans alembic.ini.
# Appelé par le serveur au démarrage : la journalisation d'uvicorn est conservée.
if config.config_file_name and not config.attributes.get("embedded"):
    fileConfig(config.config_file_name)

target_metadata = Base.metadata

# Objets gérés hors des modèles SQLAlchemy, ignorés par --autogenerate :
# la colonne calculée parcelles.geom et son index (migration 0002), ainsi que les tables
# installées par les extensions PostGIS (spatial_ref_sys, géocodeur, topologie).
OBJETS_SPATIAUX = {"geom", "ix_parcelles_geom"}


def include_object(obj, name, type_, reflected, compare_to):
    if name in OBJETS_SPATIAUX:
        return False
    table = obj if type_ == "table" else getattr(obj, "table", None)
    if reflected and compare_to is None and table is not None and table.name not in target_metadata.tables:
        return False
    return True


def run_migrations_offline() -> None:
    context.configure(
        url=str(engine.url),
        target_metadata=target_metadata,
        include_object=include_object,
        literal_binds=True,
        render_as_batch=engine.dialect.name == "sqlite",
    )
    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    connection = config.attributes.get("connection")
    if connection is not None:
        _run(connection)
    else:
        with engine.connect() as connection:
            _run(connection)


def _run(connection) -> None:
    context.configure(
        connection=connection,
        target_metadata=target_metadata,
        include_object=include_object,
        # SQLite ne sait pas modifier une colonne en place : Alembic recrée la table.
        render_as_batch=connection.dialect.name == "sqlite",
        compare_type=True,
    )
    with context.begin_transaction():
        context.run_migrations()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()

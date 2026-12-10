"""
Connexion à la base de données.

PostgreSQL avec PostGIS est la base de référence (Docker, intégration continue, production).
SQLite reste utilisable pour un démarrage local sans serveur de base de données (start.bat) :
les fonctions spatiales sont alors calculées en Python.
"""
import os

from dotenv import load_dotenv
from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

load_dotenv()


def _normaliser_url(url: str) -> str:
    """Accepte les formes courantes d'URL PostgreSQL et impose le pilote psycopg 3."""
    if url.startswith("postgres://"):
        url = "postgresql://" + url[len("postgres://"):]
    if url.startswith("postgresql://"):
        url = "postgresql+psycopg://" + url[len("postgresql://"):]
    return url


DATABASE_URL = _normaliser_url(os.getenv("DATABASE_URL", "sqlite:///./smartagri.db"))
IS_SQLITE = DATABASE_URL.startswith("sqlite")

engine = create_engine(
    DATABASE_URL,
    # SQLite : une même connexion peut servir plusieurs fils d'exécution de FastAPI.
    connect_args={"check_same_thread": False} if IS_SQLITE else {},
    # PostgreSQL : vérifie la connexion avant usage (redémarrage du serveur, coupure réseau).
    pool_pre_ping=not IS_SQLITE,
)

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()


def spatial_enabled() -> bool:
    """Vrai quand la base est PostgreSQL : la colonne parcelles.geom et ses index existent."""
    return engine.dialect.name == "postgresql"


def get_db():
    """Dépendance FastAPI : fournit une session et la ferme après usage."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

"""Index de recherche et géométrie PostGIS des parcelles

- Index sur les clés étrangères les plus consultées (parcelles d'un compte,
  historique d'un compte).
- PostgreSQL : extension PostGIS et colonne parcelles.geom (Point, WGS 84),
  calculée par la base à partir de latitude et longitude, avec index GiST.
  Elle sert aux recherches de proximité et à l'export GeoJSON.
  Sous SQLite, ces calculs sont faits par l'application.

Revision ID: 0002
Revises: 0001
Create Date: 2026-12-10
"""
from alembic import op

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_index("ix_parcelles_user_id", "parcelles", ["user_id"])
    op.create_index("ix_predictions_user_id", "predictions", ["user_id"])
    op.create_index("ix_conversations_user_id", "conversations", ["user_id"])

    if op.get_bind().dialect.name != "postgresql":
        return
    op.execute("CREATE EXTENSION IF NOT EXISTS postgis")
    # Colonne générée : toujours cohérente avec latitude et longitude, sans code applicatif.
    op.execute(
        """
        ALTER TABLE parcelles ADD COLUMN geom geometry(Point, 4326)
        GENERATED ALWAYS AS (
            CASE WHEN latitude IS NULL OR longitude IS NULL THEN NULL
                 ELSE ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)
            END
        ) STORED
        """
    )
    op.execute("CREATE INDEX ix_parcelles_geom ON parcelles USING GIST (geom)")


def downgrade() -> None:
    if op.get_bind().dialect.name == "postgresql":
        op.execute("DROP INDEX IF EXISTS ix_parcelles_geom")
        op.execute("ALTER TABLE parcelles DROP COLUMN IF EXISTS geom")
    op.drop_index("ix_conversations_user_id", table_name="conversations")
    op.drop_index("ix_predictions_user_id", table_name="predictions")
    op.drop_index("ix_parcelles_user_id", table_name="parcelles")

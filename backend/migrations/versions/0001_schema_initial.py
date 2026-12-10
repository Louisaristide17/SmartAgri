"""Schéma initial : comptes, parcelles, estimations de rendement, conversations

Revision ID: 0001
Revises:
Create Date: 2026-12-10
"""
from alembic import op
import sqlalchemy as sa

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "users",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("firstname", sa.String(100), nullable=False),
        sa.Column("lastname", sa.String(100), nullable=False),
        sa.Column("email", sa.String(255), nullable=False),
        sa.Column("phone", sa.String(30)),
        sa.Column("role", sa.String(50)),
        sa.Column("hashed_pwd", sa.String(255), nullable=False),
        sa.Column("is_active", sa.Boolean()),
        sa.Column("avatar_url", sa.String(500)),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True)),
    )
    op.create_index("ix_users_id", "users", ["id"])
    op.create_index("ix_users_email", "users", ["email"], unique=True)

    op.create_table(
        "parcelles",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("nom", sa.String(150), nullable=False),
        sa.Column("superficie", sa.Float(), nullable=False),
        sa.Column("type_sol", sa.String(50), nullable=False),
        sa.Column("culture", sa.String(80), nullable=False),
        sa.Column("latitude", sa.Float()),
        sa.Column("longitude", sa.Float()),
        sa.Column("ville", sa.String(100)),
        sa.Column("region", sa.String(30)),
        sa.Column("statut", sa.String(30)),
        sa.Column("description", sa.Text()),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True)),
    )
    op.create_index("ix_parcelles_id", "parcelles", ["id"])

    op.create_table(
        "predictions",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("parcelle_id", sa.Integer(), sa.ForeignKey("parcelles.id")),
        sa.Column("culture", sa.String(80), nullable=False),
        sa.Column("pluviometrie", sa.Float(), nullable=False),
        sa.Column("temperature", sa.Float(), nullable=False),
        sa.Column("engrais_kg", sa.Float(), nullable=False),
        sa.Column("superficie", sa.Float(), nullable=False),
        sa.Column("type_sol", sa.String(50), nullable=False),
        sa.Column("rendement_predit", sa.Float(), nullable=False),
        sa.Column("confiance", sa.Float()),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
    )
    op.create_index("ix_predictions_id", "predictions", ["id"])

    op.create_table(
        "conversations",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("role", sa.String(10), nullable=False),
        sa.Column("content", sa.Text(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
    )
    op.create_index("ix_conversations_id", "conversations", ["id"])


def downgrade() -> None:
    op.drop_table("conversations")
    op.drop_table("predictions")
    op.drop_table("parcelles")
    op.drop_table("users")

"""Página de promoción administrable: promociones y comentarios de usuarios (con aprobación)

Revision ID: 0024
Revises: 0023
"""
import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision = "0024"
down_revision = "0023"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "promociones_sitio",
        sa.Column("id", postgresql.UUID(as_uuid=False), primary_key=True),
        sa.Column("titulo", sa.String(80), nullable=False),
        sa.Column("texto", sa.String(400), nullable=False),
        sa.Column("etiqueta", sa.String(30)),
        sa.Column("boton_texto", sa.String(40)),
        sa.Column("boton_enlace", sa.String(300)),
        sa.Column("destacada", sa.Boolean(), nullable=False, server_default="false"),
        sa.Column("desde", sa.Date()),
        sa.Column("hasta", sa.Date()),
        sa.Column("activo", sa.Boolean(), nullable=False, server_default="true"),
        sa.Column("orden", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("creado_por", sa.String(200)),
        sa.Column("created_at", sa.DateTime(timezone=True)),
        sa.Column("updated_at", sa.DateTime(timezone=True)),
    )
    op.create_table(
        "comentarios_sitio",
        sa.Column("id", postgresql.UUID(as_uuid=False), primary_key=True),
        sa.Column("usuario_id", postgresql.UUID(as_uuid=False), sa.ForeignKey("usuarios.id", ondelete="CASCADE"),
                  nullable=False, unique=True),
        sa.Column("nombre", sa.String(80), nullable=False),
        sa.Column("empresa", sa.String(120)),
        sa.Column("texto", sa.String(600), nullable=False),
        sa.Column("calificacion", sa.Integer(), nullable=False),
        sa.Column("estado", sa.String(10), nullable=False, server_default="PENDIENTE"),
        sa.Column("motivo_rechazo", sa.String(300)),
        sa.Column("revisado_por", sa.String(200)),
        sa.Column("revisado_en", sa.DateTime(timezone=True)),
        sa.Column("created_at", sa.DateTime(timezone=True)),
        sa.Column("updated_at", sa.DateTime(timezone=True)),
        sa.CheckConstraint("calificacion BETWEEN 1 AND 5", name="ck_comentario_calificacion"),
    )
    op.create_index("ix_comentarios_sitio_estado", "comentarios_sitio", ["estado"])


def downgrade() -> None:
    op.drop_index("ix_comentarios_sitio_estado", table_name="comentarios_sitio")
    op.drop_table("comentarios_sitio")
    op.drop_table("promociones_sitio")

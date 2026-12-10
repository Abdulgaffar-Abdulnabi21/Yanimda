"""server logout token generation and login throttle counters

Revision ID: a61f09e3c1a2
Revises: b0f225cbe3a5
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = 'a61f09e3c1a2'
down_revision: Union[str, Sequence[str], None] = 'b0f225cbe3a5'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column('users', sa.Column('token_generation', sa.Integer(), nullable=False, server_default='0'))
    op.create_table(
        'auth_rate_buckets',
        sa.Column('key_hash', sa.String(64), primary_key=True),
        sa.Column('window_started', sa.DateTime(timezone=True), nullable=False),
        sa.Column('attempt_count', sa.Integer(), nullable=False),
    )


def downgrade() -> None:
    op.drop_table('auth_rate_buckets')
    op.drop_column('users', 'token_generation')

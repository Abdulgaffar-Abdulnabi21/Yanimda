"""Email verification, recovery and water goal without data loss.

Revision ID: c4b7d119a204
Revises: a61f09e3c1a2
"""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql
revision='c4b7d119a204'
down_revision='a61f09e3c1a2'
branch_labels=None
depends_on=None

def upgrade():
    op.drop_constraint('ck_appointments_status','appointments',type_='check')
    op.create_check_constraint('ck_appointments_status','appointments',"status IN ('scheduled', 'completed', 'not_attended', 'cancelled')")
    op.add_column('users',sa.Column('email_verified_at',sa.DateTime(timezone=True),nullable=True))
    op.add_column('users',sa.Column('email_verification_required',sa.Boolean(),nullable=False,server_default=sa.false()))
    op.add_column('users',sa.Column('water_daily_goal_ml',sa.Integer(),nullable=True))
    # Existing accounts continue signing in, but are NOT falsely claimed verified.
    # Only newly registered accounts require email verification for initial login.
    op.create_check_constraint('ck_users_water_daily_goal', 'users', 'water_daily_goal_ml IS NULL OR (water_daily_goal_ml >= 200 AND water_daily_goal_ml <= 6000)')
    op.create_table('account_codes',
        sa.Column('id',postgresql.UUID(as_uuid=True),primary_key=True),
        sa.Column('user_id',postgresql.UUID(as_uuid=True),sa.ForeignKey('users.id',ondelete='CASCADE'),nullable=False),
        sa.Column('purpose',sa.String(length=20),nullable=False),
        sa.Column('code_hash',sa.String(length=64),nullable=False),
        sa.Column('expires_at',sa.DateTime(timezone=True),nullable=False),
        sa.Column('attempts',sa.Integer(),nullable=False),
        sa.Column('sent_at',sa.DateTime(timezone=True),nullable=False),
        sa.UniqueConstraint('user_id','purpose',name='uq_account_code_user_purpose'))
    op.create_index('ix_account_codes_user_id','account_codes',['user_id'])

def downgrade():
    # Drop non-attended states before reverting enum-like check.
    op.execute("UPDATE appointments SET status='scheduled' WHERE status='not_attended'")
    op.drop_constraint('ck_appointments_status','appointments',type_='check')
    op.create_check_constraint('ck_appointments_status','appointments',"status IN ('scheduled', 'completed', 'cancelled')")
    op.drop_index('ix_account_codes_user_id',table_name='account_codes')
    op.drop_table('account_codes')
    op.drop_constraint('ck_users_water_daily_goal','users',type_='check')
    op.drop_column('users','water_daily_goal_ml')
    op.drop_column('users','email_verification_required')
    op.drop_column('users','email_verified_at')

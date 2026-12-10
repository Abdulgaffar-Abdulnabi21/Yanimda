from logging.config import fileConfig

from alembic import context

from app.db.base import Base
from app.db.session import engine

from app.models.user import User
from app.models.auth_rate_bucket import AuthRateBucket
from app.models.account_code import AccountCode
from app.models.profile import UserProfile
from app.models.medication import Medication
from app.models.medication_schedule import MedicationSchedule
from app.models.medication_log import MedicationLog
from app.models.appointment import Appointment

from app.models.task import Task
from app.models.task_log import TaskLog
from app.models.water_entry import WaterEntry


from app.models.wellness import MealEntry, ActivityEntry, WellnessJournal, VitalRecord

from app.models.care import CareInvitation, CareLink, CareCheckin, CareHelpRequest

from app.models.care_safety import CareEmergencyContact, CareCheckinSetting

config = context.config

if config.config_file_name is not None:
    fileConfig(config.config_file_name)


target_metadata = Base.metadata


def run_migrations_offline() -> None:
    url = engine.url.render_as_string(hide_password=False)

    context.configure(
        url=url,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
        compare_type=True,
    )

    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    with engine.connect() as connection:
        context.configure(
            connection=connection,
            target_metadata=target_metadata,
            compare_type=True,
        )

        with context.begin_transaction():
            context.run_migrations()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
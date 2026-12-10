"""Short-lived, hashed email codes. No plaintext codes are saved."""
import uuid
from datetime import datetime
from sqlalchemy import DateTime, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column
from app.db.base import Base

class AccountCode(Base):
    __tablename__ = 'account_codes'
    __table_args__ = (UniqueConstraint('user_id','purpose',name='uq_account_code_user_purpose'),)
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True),primary_key=True,default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True),ForeignKey('users.id',ondelete='CASCADE'),nullable=False,index=True)
    purpose: Mapped[str] = mapped_column(String(20),nullable=False)
    code_hash: Mapped[str] = mapped_column(String(64),nullable=False)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True),nullable=False)
    attempts: Mapped[int] = mapped_column(Integer,nullable=False,default=0)
    sent_at: Mapped[datetime] = mapped_column(DateTime(timezone=True),nullable=False)

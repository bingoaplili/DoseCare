"""Family sharing tables (new): one row per share, plus an access log."""
from sqlalchemy import JSON, Column, DateTime, ForeignKey, Index, Integer, String, text
from sqlalchemy.sql import func

from ..database.database import Base


class FamilyShare(Base):
    """An invitation that becomes an active share once accepted. The invitee is identified by
    e-mail, so inviting never reveals whether an address belongs to a DoseCare account."""

    __tablename__ = "family_shares"
    __table_args__ = (
        Index(
            "uq_family_share_active",
            "owner_id",
            "invitee_email",
            unique=True,
            postgresql_where=text("status IN ('pending','accepted')"),
            sqlite_where=text("status IN ('pending','accepted')"),
        ),
    )

    id = Column(Integer, primary_key=True, index=True)
    owner_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    invitee_email = Column(String(255), nullable=False, index=True)  # lower-case
    viewer_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), index=True)  # set on accept
    status = Column(String(12), nullable=False, default="pending")
    permissions = Column(JSON, nullable=False)  # list of permission names the OWNER chose
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    responded_at = Column(DateTime(timezone=True))
    ended_at = Column(DateTime(timezone=True))


class FamilyAccessLog(Base):
    __tablename__ = "family_access_logs"

    id = Column(Integer, primary_key=True)
    share_id = Column(Integer, ForeignKey("family_shares.id", ondelete="CASCADE"), nullable=False, index=True)
    owner_id = Column(Integer, nullable=False, index=True)
    actor_id = Column(Integer, nullable=False)
    action = Column(String(30), nullable=False)  # invited | accepted | rejected | cancelled | revoked | left | permissions_changed | viewed_medicines | viewed_adherence | denied
    created_at = Column(DateTime(timezone=True), server_default=func.now())

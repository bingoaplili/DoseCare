"""
SQLAlchemy model for the `users` table.
Only the fields Week 3 needs: id, full_name, email (unique), password_hash,
created_at. There is no plain-text password column - only the hash.
"""
from sqlalchemy import Column, DateTime, Integer, String
from sqlalchemy.sql import func

from ..database.database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    full_name = Column(String(120), nullable=False)
    email = Column(String(255), unique=True, index=True, nullable=False)
    password_hash = Column(String(255), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

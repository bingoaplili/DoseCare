"""
SQLAlchemy engine, session, and declarative base for the DoseCare
backend. All models (app/models/*.py) inherit from Base.
"""
from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

from ..core.config import settings

engine = create_engine(settings.DATABASE_URL)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()


def get_db():
    """FastAPI dependency that provides a database session per request
    and always closes it afterward, even if an error occurs."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

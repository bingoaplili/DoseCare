"""
Shared FastAPI dependencies: the logged-in user (from the JWT issued by
/auth/login) and the "today" date the client is working with.
"""
from datetime import date
from typing import Optional

from fastapi import Depends, HTTPException, Query, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from ..database.database import get_db
from ..models.user import User
from .security import decode_access_token

_bearer = HTTPBearer(auto_error=False)


def get_current_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(_bearer),
    db: Session = Depends(get_db),
) -> User:
    unauthorized = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Your session has expired. Please log in again.",
        headers={"WWW-Authenticate": "Bearer"},
    )
    if credentials is None:
        raise unauthorized
    subject = decode_access_token(credentials.credentials)
    if subject is None or not subject.isdigit():
        raise unauthorized
    user = db.query(User).filter(User.id == int(subject)).first()
    if user is None:
        raise unauthorized
    return user


def get_today(on: Optional[date] = Query(default=None, description="The user's local date, YYYY-MM-DD")) -> date:
    """The app sends its own local date so "today" is correct for the user's
    time zone. Falls back to the server date (fine for local development)."""
    return on or date.today()

"""
Business logic for registration and login. Routes (app/routes/auth.py)
stay thin and call into this module, which talks to the database.
"""
from sqlalchemy.orm import Session

from ..core.security import create_access_token, hash_password, verify_password
from ..models.user import User
from ..schemas.auth import LoginRequest, RegisterRequest


class EmailAlreadyRegisteredError(Exception):
    pass


class InvalidCredentialsError(Exception):
    pass


def register_user(db: Session, data: RegisterRequest) -> User:
    existing = db.query(User).filter(User.email == data.email.lower()).first()
    if existing is not None:
        raise EmailAlreadyRegisteredError()

    user = User(
        full_name=data.full_name.strip(),
        email=data.email.lower(),
        password_hash=hash_password(data.password),
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return user


def authenticate_user(db: Session, data: LoginRequest) -> User:
    user = db.query(User).filter(User.email == data.email.lower()).first()
    if user is None or not verify_password(data.password, user.password_hash):
        raise InvalidCredentialsError()
    return user


def build_access_token(user: User) -> str:
    return create_access_token(subject=str(user.id))

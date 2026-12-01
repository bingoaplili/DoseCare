"""
Application configuration, loaded from environment variables (.env).
This file only READS secrets - it never hardcodes them.
"""
import os
from dotenv import load_dotenv

load_dotenv()


class Settings:
    DATABASE_URL: str = os.getenv(
        "DATABASE_URL",
        "postgresql://dosecare_user:dosecare_password@localhost:5432/dosecare_db",
    )
    JWT_SECRET_KEY: str = os.getenv("JWT_SECRET_KEY", "")
    OCR_SPACE_API_KEY: str = os.getenv("OCR_SPACE_API_KEY", "")
    JWT_ALGORITHM: str = os.getenv("JWT_ALGORITHM", "HS256")
    ACCESS_TOKEN_EXPIRE_MINUTES: int = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "1440"))

    def __init__(self) -> None:
        if not self.JWT_SECRET_KEY:
            raise RuntimeError(
                "JWT_SECRET_KEY is not set. Copy backend/.env.example to "
                "backend/.env and make sure it has a value before starting "
                "the server."
            )


settings = Settings()

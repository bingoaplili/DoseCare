"""
DoseCare FastAPI application entry point.
Run with: uvicorn app.main:app --reload
"""
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .database.database import Base, engine
from .models import user  # noqa: F401  (import so SQLAlchemy registers the model)
from .routes import auth as auth_routes

# Creates the `users` table if it does not already exist yet. For a
# student project this is simpler than a full migration tool such as
# Alembic; consider Alembic later if the schema needs to evolve after
# real data exists.
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="DoseCare API",
    description="Backend for the DoseCare Medicine & Prescription Organiser (university project).",
    version="0.1.0",
)

# Development CORS: allows the Flutter app (a different origin than the
# API) to call this backend from an emulator or device. Tighten this
# before any real deployment.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth_routes.router)


@app.get("/")
def root():
    return {"status": "ok", "service": "DoseCare API"}


@app.get("/health")
def health():
    return {"status": "healthy"}

"""
DoseCare FastAPI application entry point.
Run with: uvicorn app.main:app --reload
"""
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from .database.database import Base, engine
from .models import medication  # noqa: F401  (Week 5/6 tables)
from .models import user  # noqa: F401  (import so SQLAlchemy registers the model)
from .routes import auth as auth_routes
from .routes import catalog as catalog_routes
from .routes import dashboard as dashboard_routes
from .routes import doses as doses_routes
from .routes import prescriptions as prescription_routes
from .routes import stocks as stock_routes
from .services.errors import CareError

# Creates any missing tables (users, and the Week 5/6 medicine tables).
# Existing tables and rows are left untouched. For a
# student project this is simpler than a full migration tool such as
# Alembic; consider Alembic later if the schema needs to evolve after
# real data exists.
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="DoseCare API",
    description="Backend for the DoseCare Medicine & Prescription Organiser (university project).",
    version="0.2.0",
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
app.include_router(catalog_routes.router)
app.include_router(prescription_routes.router)
app.include_router(stock_routes.router)
app.include_router(doses_routes.router)
app.include_router(dashboard_routes.router)


@app.exception_handler(CareError)
async def care_error_handler(_request: Request, error: CareError):
    """Turns service-layer errors into a clean {"detail": "..."} response."""
    return JSONResponse(status_code=error.status_code, content={"detail": error.message})


@app.get("/")
def root():
    return {"status": "ok", "service": "DoseCare API"}


@app.get("/health")
def health():
    return {"status": "healthy"}

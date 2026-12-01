"""
Prescription scanning, step 2 (Week 11): structure OCR text into reviewable drafts.

The phone reads the photo on the device (OCR). Only the recognised TEXT is sent
here. Nothing is saved by this endpoint; the app creates a prescription only
after the user reviews and confirms.
"""
from fastapi import APIRouter, Depends, Request
from sqlalchemy.orm import Session

from ..core.deps import get_current_user
from ..database.database import get_db
from ..models.user import User
from ..schemas.drugs import CandidateOut, ScanItemOut, ScanParseIn, ScanParseOut
from ..core.uploads import read_limited_body
from ..services import ai_vision, drug_service, file_service, english_ocr
from ..services.errors import CareError
from ..services.prescription_parser import build_candidates_lookup, parse_prescription_text

router = APIRouter(prefix="/prescription-scan", tags=["prescription-scan"])


def _candidate(c) -> CandidateOut:
    return CandidateOut(
        brand_id=c.brand_id, brand_name=c.brand_name, strength_label=c.strength_label,
        generic_name=c.generic_name, manufacturer=c.manufacturer, exact=c.exact,
    )


@router.post("/parse", response_model=ScanParseOut)
def parse(data: ScanParseIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    lookup = build_candidates_lookup(drug_service.brand_rows(db))
    result = parse_prescription_text(data.text, lookup)
    items = [
        ScanItemOut(
            raw_line=i.raw_line, name=i.name, form=i.form, strength=i.strength, dose_amount=i.dose_amount,
            frequency=i.frequency, custom_slots=i.custom_slots, duration_days=i.duration_days,
            food_instruction=i.food_instruction, instructions=i.instructions, match_status=i.match_status,
            selected=_candidate(i.selected) if i.selected else None,
            candidates=[_candidate(c) for c in i.candidates],
            uncertain_fields=i.uncertain_fields, needs_review=True,
        )
        for i in result.items
    ]
    return ScanParseOut(items=items, unparsed_lines=result.unparsed_lines, doctor_name=result.doctor_name)


@router.get("/ai-status")
def ai_status(user: User = Depends(get_current_user)):
    """Tells the app whether the optional AI helper is available on this server."""
    provider = ai_vision.get_provider()
    return {"available": provider is not None, "provider": provider.name if provider else None}


@router.post("/ai-text")
async def ai_text(request: Request, user: User = Depends(get_current_user)):
    """Optional: extract text from an image with an AI provider. The app only calls
    this after the user explicitly agreed to send the image. Returns TEXT only."""
    provider = ai_vision.get_provider()
    if provider is None:
        raise CareError("AI assistance is not set up on this server.", 501)
    data = await read_limited_body(request)
    _name, content_type, _ext = file_service.checked_upload(data, "scan")
    return {"text": provider.extract_text(data, content_type), "provider": provider.name}


@router.post("/ocr")
async def ocr(request: Request, user: User = Depends(get_current_user)):
    """Read a prescription photo with Tesseract (Bengali + English) on this server.
    Body: the raw image bytes. The text is returned for review; nothing is saved."""
    data = await read_limited_body(request)
    file_service.checked_upload(data, "scan")
    result = english_ocr.read_image(data)
    return {
        "available": result.available,
        "text": result.text,
        "lines": [{"text": l.text, "confidence": l.confidence, "uncertain": l.uncertain} for l in result.lines],
        "confidence": result.confidence,
        "languages": result.languages_used,
        "engine": result.engine,
        "bengali_available": result.bengali_available,
        "has_bengali_text": result.has_bengali_text,
        "message": result.message,
        "notice": "English OCR can misread medicine names and strengths, especially handwriting. Please review every line before saving.",
    }

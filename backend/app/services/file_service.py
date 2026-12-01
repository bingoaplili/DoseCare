"""
Weeks 8-9: files. Prescription photo attachments and lab-report documents.

The file type is decided by looking at the file's first bytes ("magic
numbers"), never by trusting the filename or the client's Content-Type, and
only images and PDFs up to 10 MB are accepted.
"""
import os
from datetime import date, timedelta
from typing import List, Optional, Tuple

from sqlalchemy import func, or_
from sqlalchemy.orm import Session, joinedload

from ..models.medication import MedicalField, Prescription
from ..models.records import LabReport, PrescriptionAttachment
from ..schemas.records import LabReportIn, LabReportOut
from .errors import CareError
from .medication_service import _like

MAX_BYTES = 10 * 1024 * 1024
MAX_ATTACHMENTS_PER_PRESCRIPTION = 10


def sniff_file_type(data: bytes) -> Optional[Tuple[str, str]]:
    """Returns (content_type, extension) for a supported file, else None."""
    if data.startswith(b"%PDF"):
        return "application/pdf", ".pdf"
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg", ".jpg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png", ".png"
    if data[:6] in (b"GIF87a", b"GIF89a"):
        return "image/gif", ".gif"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp", ".webp"
    return None


def checked_upload(data: bytes, filename: Optional[str]) -> Tuple[str, str, str]:
    """Validates an uploaded file. Returns (safe_filename, content_type, extension)."""
    if not data:
        raise CareError("The selected file is empty.", 400)
    if len(data) > MAX_BYTES:
        raise CareError("This file is larger than 10 MB. Please choose a smaller file.", 413)
    kind = sniff_file_type(data)
    if kind is None:
        raise CareError("Only PDF files and images (JPG, PNG, WEBP, GIF) can be attached.", 415)
    content_type, extension = kind
    base = os.path.basename((filename or "").replace("\\", "/")).strip()
    stem = os.path.splitext(base)[0][:120].strip() or "attachment"
    return f"{stem}{extension}", content_type, extension


# ---------- Prescription attachments ----------

def _owned_prescription(db: Session, user_id: int, prescription_id: int) -> Prescription:
    prescription = (
        db.query(Prescription)
        .filter(Prescription.id == prescription_id, Prescription.user_id == user_id)
        .first()
    )
    if prescription is None:
        raise CareError("Prescription not found.", 404)
    return prescription


def list_attachments(db: Session, user_id: int, prescription_id: int) -> List[PrescriptionAttachment]:
    _owned_prescription(db, user_id, prescription_id)
    return (
        db.query(PrescriptionAttachment)
        .filter(
            PrescriptionAttachment.user_id == user_id,
            PrescriptionAttachment.prescription_id == prescription_id,
        )
        .order_by(PrescriptionAttachment.id)
        .all()
    )


def add_attachment(
    db: Session, user_id: int, prescription_id: int, data: bytes, filename: Optional[str]
) -> PrescriptionAttachment:
    _owned_prescription(db, user_id, prescription_id)
    existing = (
        db.query(func.count(PrescriptionAttachment.id))
        .filter(PrescriptionAttachment.prescription_id == prescription_id)
        .scalar()
    )
    if existing >= MAX_ATTACHMENTS_PER_PRESCRIPTION:
        raise CareError("A prescription can have up to 10 attachments.", 400)
    safe_name, content_type, _ = checked_upload(data, filename)
    item = PrescriptionAttachment(
        user_id=user_id,
        prescription_id=prescription_id,
        filename=safe_name,
        content_type=content_type,
        size_bytes=len(data),
        data=data,
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


def _owned_attachment(db: Session, user_id: int, attachment_id: int) -> PrescriptionAttachment:
    item = (
        db.query(PrescriptionAttachment)
        .filter(PrescriptionAttachment.id == attachment_id, PrescriptionAttachment.user_id == user_id)
        .first()
    )
    if item is None:
        raise CareError("Attachment not found.", 404)
    return item


def attachment_file(db: Session, user_id: int, attachment_id: int) -> Tuple[bytes, str, str]:
    item = _owned_attachment(db, user_id, attachment_id)
    return bytes(item.data), item.content_type, item.filename


def delete_attachment(db: Session, user_id: int, attachment_id: int) -> None:
    db.delete(_owned_attachment(db, user_id, attachment_id))
    db.commit()


# ---------- Lab reports ----------

def lab_report_out(report: LabReport) -> LabReportOut:
    return LabReportOut(
        id=report.id,
        title=report.title,
        report_type=report.report_type,
        report_date=report.report_date,
        field_id=report.field_id,
        field_name=report.field.name if report.field else None,
        notes=report.notes,
        has_file=report.filename is not None,
        filename=report.filename,
        content_type=report.content_type,
        size_bytes=report.size_bytes,
        created_at=report.created_at,
    )


def _owned_report(db: Session, user_id: int, report_id: int) -> LabReport:
    report = (
        db.query(LabReport)
        .options(joinedload(LabReport.field))
        .filter(LabReport.id == report_id, LabReport.user_id == user_id)
        .first()
    )
    if report is None:
        raise CareError("Report not found.", 404)
    return report


def _check_field(db: Session, user_id: int, field_id: Optional[int]) -> None:
    if field_id is None:
        return
    found = (
        db.query(MedicalField.id)
        .filter(MedicalField.id == field_id, MedicalField.user_id == user_id)
        .first()
    )
    if found is None:
        raise CareError("The selected medical field could not be found.", 404)


def list_reports(
    db: Session,
    user_id: int,
    q: Optional[str] = None,
    field_id: Optional[int] = None,
    report_type: Optional[str] = None,
    date_from: Optional[date] = None,
    date_to: Optional[date] = None,
) -> List[LabReportOut]:
    query = db.query(LabReport).options(joinedload(LabReport.field)).filter(LabReport.user_id == user_id)
    if field_id is not None:
        query = query.filter(LabReport.field_id == field_id)
    if report_type:
        query = query.filter(func.lower(LabReport.report_type) == report_type.strip().lower())
    if date_from is not None:
        query = query.filter(LabReport.report_date >= date_from)
    if date_to is not None:
        query = query.filter(LabReport.report_date <= date_to)
    if q and q.strip():
        pattern = _like(q)
        query = query.filter(
            or_(
                func.lower(LabReport.title).like(pattern, escape="\\"),
                func.lower(func.coalesce(LabReport.report_type, "")).like(pattern, escape="\\"),
                func.lower(func.coalesce(LabReport.notes, "")).like(pattern, escape="\\"),
            )
        )
    rows = query.order_by(LabReport.report_date.desc(), LabReport.id.desc()).all()
    return [lab_report_out(r) for r in rows]


def get_report(db: Session, user_id: int, report_id: int) -> LabReportOut:
    return lab_report_out(_owned_report(db, user_id, report_id))


def _check_date(report_date: date, today: date) -> None:
    if report_date > today + timedelta(days=1):
        raise CareError("The report date cannot be in the future.", 400)


def create_report(db: Session, user_id: int, data: LabReportIn, today: date) -> LabReportOut:
    _check_field(db, user_id, data.field_id)
    _check_date(data.report_date, today)
    report = LabReport(user_id=user_id, **data.model_dump())
    db.add(report)
    db.commit()
    return get_report(db, user_id, report.id)


def update_report(db: Session, user_id: int, report_id: int, data: LabReportIn, today: date) -> LabReportOut:
    report = _owned_report(db, user_id, report_id)
    _check_field(db, user_id, data.field_id)
    _check_date(data.report_date, today)
    for key, value in data.model_dump().items():
        setattr(report, key, value)
    db.commit()
    return get_report(db, user_id, report_id)


def delete_report(db: Session, user_id: int, report_id: int) -> None:
    db.delete(_owned_report(db, user_id, report_id))
    db.commit()


def set_report_file(db: Session, user_id: int, report_id: int, data: bytes, filename: Optional[str]) -> LabReportOut:
    report = _owned_report(db, user_id, report_id)
    safe_name, content_type, _ = checked_upload(data, filename)
    report.filename = safe_name
    report.content_type = content_type
    report.size_bytes = len(data)
    report.data = data
    db.commit()
    return get_report(db, user_id, report_id)


def report_file(db: Session, user_id: int, report_id: int) -> Tuple[bytes, str, str]:
    report = _owned_report(db, user_id, report_id)
    if report.filename is None or report.data is None:
        raise CareError("This report has no file attached.", 404)
    return bytes(report.data), report.content_type, report.filename


def remove_report_file(db: Session, user_id: int, report_id: int) -> LabReportOut:
    report = _owned_report(db, user_id, report_id)
    report.filename = None
    report.content_type = None
    report.size_bytes = None
    report.data = None
    db.commit()
    return get_report(db, user_id, report_id)

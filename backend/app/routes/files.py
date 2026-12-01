"""Download / delete a prescription attachment, and lab report CRUD + files."""
from datetime import date
from typing import List, Optional

from fastapi import APIRouter, Depends, Query, Request, Response, status
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..core.uploads import file_response, read_limited_body
from ..database.database import get_db
from ..models.user import User
from ..schemas.records import LabReportIn, LabReportOut
from ..services import file_service

router = APIRouter(tags=["files"])


@router.get("/attachments/{attachment_id}/file")
def download_attachment(attachment_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    data, content_type, filename = file_service.attachment_file(db, user.id, attachment_id)
    return file_response(data, content_type, filename)


@router.delete("/attachments/{attachment_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_attachment(attachment_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    file_service.delete_attachment(db, user.id, attachment_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ---------- Lab reports (Week 9) ----------

@router.get("/lab-reports", response_model=List[LabReportOut])
def list_reports(
    q: Optional[str] = Query(default=None, max_length=100),
    field_id: Optional[int] = None,
    report_type: Optional[str] = Query(default=None, max_length=60),
    date_from: Optional[date] = None,
    date_to: Optional[date] = None,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return file_service.list_reports(db, user.id, q, field_id, report_type, date_from, date_to)


@router.post("/lab-reports", response_model=LabReportOut, status_code=status.HTTP_201_CREATED)
def create_report(
    data: LabReportIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return file_service.create_report(db, user.id, data, today)


@router.get("/lab-reports/{report_id}", response_model=LabReportOut)
def get_report(report_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return file_service.get_report(db, user.id, report_id)


@router.put("/lab-reports/{report_id}", response_model=LabReportOut)
def update_report(
    report_id: int,
    data: LabReportIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return file_service.update_report(db, user.id, report_id, data, today)


@router.delete("/lab-reports/{report_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_report(report_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    file_service.delete_report(db, user.id, report_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.put("/lab-reports/{report_id}/file", response_model=LabReportOut)
async def upload_report_file(
    report_id: int,
    request: Request,
    filename: Optional[str] = Query(default=None, max_length=200),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    """Attach (or replace) the report's file. The body is the raw file."""
    data = await read_limited_body(request)
    return file_service.set_report_file(db, user.id, report_id, data, filename)


@router.get("/lab-reports/{report_id}/file")
def download_report_file(report_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    data, content_type, filename = file_service.report_file(db, user.id, report_id)
    return file_response(data, content_type, filename)


@router.delete("/lab-reports/{report_id}/file", response_model=LabReportOut)
def remove_report_file(report_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return file_service.remove_report_file(db, user.id, report_id)

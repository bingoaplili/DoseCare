"""
Database glue for Weeks 9-10: turns the user's prescriptions and dose logs
into the plain objects adherence_logic.py works on, then shapes the
responses for the dose history and the adherence dashboard.
"""
from datetime import date, timedelta
from typing import Dict, List, Optional

from sqlalchemy.orm import Session, joinedload, selectinload

from ..models.drugs import MedicineBrandEvent
from ..models.medication import DoseLog, Medicine
from ..schemas.adherence import (
    AdherenceOut,
    CountsOut,
    DayPoint,
    DoseHistoryItem,
    MedicineAdherence,
    PeriodPoint,
)
from .adherence_logic import (
    Counts,
    DoseEntry,
    LogInfo,
    MedPlan,
    current_streak,
    expand_doses,
    group_by_day,
    group_by_medicine,
    group_by_month,
    group_by_week,
    months_back,
    tally,
    week_start,
)
from .brand_names import display_name
from .brand_timeline import active_name_on
from .errors import CareError
from .pause_logic import parse_ranges
from .medication_service import parse_repeat_days

_MAX_LOOKBACK_DAYS = 365
_MONTH_NAMES = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


def _plans(db: Session, user_id: int) -> List[MedPlan]:
    medicines = (
        db.query(Medicine)
        .options(selectinload(Medicine.schedules), joinedload(Medicine.prescription))
        .filter(Medicine.user_id == user_id)
        .all()
    )
    plans: List[MedPlan] = []
    for medicine in medicines:
        rx = medicine.prescription
        if rx.status == "draft" or not medicine.schedules:
            continue
        auto_from: Optional[date] = None
        if rx.status == "active":
            created = rx.created_at.date() if rx.created_at is not None else rx.start_date
            auto_from = max(rx.start_date, created + timedelta(days=1))
        plans.append(
            MedPlan(
                medicine_id=medicine.id,
                name=medicine.name,  # PRESCRIBED name; the shown name is resolved per dose date
                start_date=rx.start_date,
                duration_days=medicine.duration_days,
                repeat_days=parse_repeat_days(medicine.repeat_days) or None,
                slot_times={s.slot: s.dose_time.strftime("%H:%M") for s in medicine.schedules},
                auto_missed_from=auto_from,
                paused=parse_ranges(medicine.pause_ranges),
            )
        )
    return plans


def _logs(db: Session, user_id: int, start: date, end: date) -> Dict[tuple, LogInfo]:
    rows = (
        db.query(DoseLog)
        .filter(DoseLog.user_id == user_id, DoseLog.dose_date >= start, DoseLog.dose_date <= end)
        .all()
    )
    return {(r.medicine_id, r.slot, r.dose_date): LogInfo(r.status, r.id, r.taken_at) for r in rows}


def _brand_timelines(db: Session, user_id: int, medicine_ids) -> Dict[int, list]:
    """{medicine_id: [(event, brand_name, day recorded), ...]} for resolving the active brand per dose date."""
    if not medicine_ids:
        return {}
    rows = (
        db.query(MedicineBrandEvent)
        .filter(MedicineBrandEvent.user_id == user_id, MedicineBrandEvent.medicine_id.in_(list(medicine_ids)))
        .order_by(MedicineBrandEvent.id)
        .all()
    )
    result: Dict[int, list] = {}
    for row in rows:
        recorded = row.created_at.date() if row.created_at is not None else date.min
        result.setdefault(row.medicine_id, []).append((row.event, row.brand_name, recorded))
    return result


def _counts_out(counts: Counts) -> CountsOut:
    return CountsOut(
        scheduled=counts.scheduled,
        taken=counts.taken,
        skipped=counts.skipped,
        missed=counts.missed,
        percent=counts.percent,
    )


def _entries(db: Session, user_id: int, start: date, end: date, today: date) -> List[DoseEntry]:
    plans = _plans(db, user_id)
    logs = _logs(db, user_id, start, end)
    return expand_doses(plans, logs, start, end, today)


# ---------- Dose history (Week 9) ----------

def dose_history(
    db: Session,
    user_id: int,
    start: date,
    end: date,
    today: date,
    status: Optional[str] = None,
    q: Optional[str] = None,
) -> List[DoseHistoryItem]:
    if start > end:
        raise CareError("The start date must be before the end date.", 400)
    if (end - start).days > _MAX_LOOKBACK_DAYS:
        raise CareError("Please choose a range of one year or less.", 400)
    entries = _entries(db, user_id, start, end, today)
    if status:
        entries = [e for e in entries if e.status == status]
    if q and q.strip():
        needle = q.strip().lower()
        entries = [e for e in entries if needle in e.name.lower()]
    entries.sort(key=lambda e: (e.dose_date, e.dose_time, e.name.lower()), reverse=True)
    timelines = _brand_timelines(db, user_id, {e.medicine_id for e in entries})
    return [
        DoseHistoryItem(
            dose_log_id=e.log_id,
            medicine_id=e.medicine_id,
            medicine_name=active_name_on(e.name, timelines.get(e.medicine_id, []), e.dose_date),
            slot=e.slot,
            dose_date=e.dose_date,
            scheduled_time=e.dose_time,
            status=e.status,
            logged=e.logged,
            acted_at=e.acted_at,
        )
        for e in entries
    ]


# ---------- Adherence dashboard (Week 10) ----------

def build_adherence(db: Session, user_id: int, today: date) -> AdherenceOut:
    plans = _plans(db, user_id)
    earliest = min((p.start_date for p in plans), default=None)
    first_log = (
        db.query(DoseLog.dose_date)
        .filter(DoseLog.user_id == user_id)
        .order_by(DoseLog.dose_date)
        .first()
    )
    if first_log is not None:
        earliest = first_log[0] if earliest is None else min(earliest, first_log[0])
    if earliest is None:
        return _empty(today)

    floor = today - timedelta(days=_MAX_LOOKBACK_DAYS)
    start = max(earliest, floor)
    logs = _logs(db, user_id, start, today)
    entries = expand_doses(plans, logs, start, today, today)

    seven = today - timedelta(days=6)
    thirty = today - timedelta(days=29)
    month_start = today.replace(day=1)
    this_week_start = week_start(today)

    last_30 = [e for e in entries if e.dose_date >= thirty]
    per_day = group_by_day(entries)

    daily = []
    for offset in range(29, -1, -1):
        day = today - timedelta(days=offset)
        counts = per_day.get(day, Counts())
        daily.append(DayPoint(day=day, **_counts_out(counts).model_dump()))

    per_week = group_by_week(entries)
    weekly = []
    for offset in range(7, -1, -1):
        monday = this_week_start - timedelta(days=7 * offset)
        counts = per_week.get(monday, Counts())
        weekly.append(
            PeriodPoint(
                start=monday,
                label=f"{_MONTH_NAMES[monday.month - 1]} {monday.day}",
                **_counts_out(counts).model_dump(),
            )
        )

    per_month = group_by_month(entries)
    monthly = []
    for first_of_month in months_back(today, 6):
        counts = per_month.get(first_of_month, Counts())
        monthly.append(
            PeriodPoint(
                start=first_of_month,
                label=_MONTH_NAMES[first_of_month.month - 1],
                **_counts_out(counts).model_dump(),
            )
        )

    grouped = group_by_medicine(last_30)
    shown = {
        m.id: display_name(m)  # the brand the patient currently takes
        for m in db.query(Medicine).filter(Medicine.user_id == user_id, Medicine.id.in_([k[0] for k in grouped]))
    }
    by_medicine = [
        MedicineAdherence(medicine_id=mid, name=shown.get(mid, name), **_counts_out(counts).model_dump())
        for (mid, name), counts in grouped.items()
    ]
    by_medicine.sort(key=lambda m: (m.percent if m.percent is not None else 101, m.name.lower()))

    return AdherenceOut(
        for_date=today,
        overall=_counts_out(tally(entries)),
        last_7_days=_counts_out(tally(e for e in entries if e.dose_date >= seven)),
        last_30_days=_counts_out(tally(last_30)),
        this_week=_counts_out(tally(e for e in entries if e.dose_date >= this_week_start)),
        this_month=_counts_out(tally(e for e in entries if e.dose_date >= month_start)),
        daily=daily,
        weekly=weekly,
        monthly=monthly,
        by_medicine=by_medicine,
        streak_days=current_streak(per_day, today),
        tracking_since=min((e.dose_date for e in entries), default=None),
    )


def _empty(today: date) -> AdherenceOut:
    return AdherenceOut(
        for_date=today,
        overall=CountsOut(),
        last_7_days=CountsOut(),
        last_30_days=CountsOut(),
        this_week=CountsOut(),
        this_month=CountsOut(),
        daily=[DayPoint(day=today - timedelta(days=o)) for o in range(29, -1, -1)],
        weekly=[
            PeriodPoint(
                start=week_start(today) - timedelta(days=7 * o),
                label=f"{_MONTH_NAMES[(week_start(today) - timedelta(days=7 * o)).month - 1]} "
                f"{(week_start(today) - timedelta(days=7 * o)).day}",
            )
            for o in range(7, -1, -1)
        ],
        monthly=[PeriodPoint(start=m, label=_MONTH_NAMES[m.month - 1]) for m in months_back(today, 6)],
    )

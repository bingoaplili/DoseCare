"""
Turns OCR text from a prescription into REVIEWABLE drafts (Week 11).

Safety rules built into this module:
  * it only returns what it can actually find in the text; a missing dose,
    frequency or duration stays None and is listed in `uncertain_fields`;
  * medicine names are only matched against the medicine database (exact
    name = "matched"; close spelling = "uncertain" suggestion); nothing is
    invented;
  * every item has needs_review = True, because the user must confirm
    before anything is created. This module never creates schedules.
"""
import difflib
import re
from dataclasses import dataclass, field
from typing import Callable, Dict, List, Optional, Sequence

BANGLA_DIGITS = str.maketrans("০১২৩৪৫৬৭৮৯", "0123456789")
CIRCLED_DIGITS = {ord(ch): f"{i}. " for i, ch in enumerate("①②③④⑤⑥⑦⑧⑨", start=1)}
FORM_PREFIXES = {
    "tab": "tablet", "tablet": "tablet", "cap": "capsule", "capsule": "capsule",
    "syp": "liquid", "syrup": "liquid", "susp": "liquid", "inj": "other",
    "oint": "topical", "cream": "topical", "gel": "topical", "soap": "topical", "drop": "liquid",
}
_FORM_RE = re.compile(r"^(?:\d+\s*[.)]?\s*)?(?:rx\s*[:.]?\s*)?(tab|tablet|cap|capsule|syp|syrup|susp|inj|oint|cream|gel|drop)s?\b\.?\s*", re.I)
_NUMBER_RE = re.compile(r"^\s*(?:\d+\s*[.)]?\s+)")
_STRENGTH_RE = re.compile(r"\b(\d+(?:\.\d+)?)\s*(mcg|mg|g|ml|iu)\b(?:\s*/\s*\d*\s*ml)?", re.I)
_PATTERN_RE = re.compile(r"(?<![\w/])([0-9]|½|1/2)\s*[+\-–]\s*([0-9]|½|1/2)\s*[+\-–]\s*([0-9]|½|1/2)(?![\w/])")
_DURATION_RE = re.compile(r"(?:x|for|×)?\s*(\d+)\s*(days?|d|weeks?|wks?|w|months?|mos?)\b", re.I)
_SEVENTH_RE = re.compile(r"[x×]\s*(\d+)\s*/\s*7\b", re.I)
_HEADER_RE = re.compile(r"^(?:dr\.?|doctor|name|patient|age|sex|date|weight|bp|address|phone|mobile|reg|bmdc|chamber|hospital|clinic|diagnosis|c/c|o/e|adv|advice|follow)\b", re.I)


@dataclass
class Candidate:
    brand_id: int
    brand_name: str
    strength_label: Optional[str]
    generic_name: str
    manufacturer: Optional[str]
    exact: bool


@dataclass
class ParsedItem:
    raw_line: str
    name: str
    form: Optional[str] = None
    strength: Optional[str] = None
    dose_amount: Optional[float] = None
    frequency: Optional[str] = None
    custom_slots: Optional[List[str]] = None
    duration_days: Optional[int] = None
    food_instruction: Optional[str] = None
    instructions: List[str] = field(default_factory=list)
    match_status: str = "unknown"  # matched | uncertain | unknown
    selected: Optional[Candidate] = None
    candidates: List[Candidate] = field(default_factory=list)
    uncertain_fields: List[str] = field(default_factory=list)
    needs_review: bool = True


@dataclass
class ParseResult:
    items: List[ParsedItem]
    unparsed_lines: List[str]
    doctor_name: Optional[str] = None


Lookup = Callable[[str, Optional[str]], List[Candidate]]


def _frac(token: str) -> float:
    return 0.5 if token in ("½", "1/2") else float(token)


def parse_frequency(line: str):
    """Returns (frequency, custom_slots, dose_amount, note). Any may be None."""
    m = _PATTERN_RE.search(line)
    if m:
        amounts = [_frac(g) for g in m.groups()]
        slots = [s for s, a in zip(("morning", "afternoon", "night"), amounts) if a > 0]
        if not slots:
            return None, None, None, "Frequency pattern shows no doses."
        taken = {a for a in amounts if a > 0}
        dose = taken.pop() if len(taken) == 1 else None
        if slots == ["morning"]:
            freq, custom = "once_daily", None
        elif slots == ["morning", "night"]:
            freq, custom = "twice_daily", None
        elif slots == ["morning", "afternoon", "night"]:
            freq, custom = "three_times_daily", None
        else:
            freq, custom = "custom", slots
        return freq, custom, dose, (None if dose else "Different amounts at different times; please set the dose.")
    low = line.lower()
    if re.search(r"\b(qid|q\.i\.d|four times|4 times)\b", low):
        return None, None, None, "Four times a day is not supported; choose the times yourself."
    if re.search(r"\b(tds|tid|t\.d\.s|thrice|three times)\b", low):
        return "three_times_daily", None, None, None
    if re.search(r"\b(bd|bid|b\.d|twice|two times)\b", low):
        return "twice_daily", None, None, None
    if re.search(r"\b(hs|h\.s|at bedtime|bed time|at night|nocte)\b", low):
        return "custom", ["night"], None, None
    if re.search(r"\b(od|o\.d|once daily|once a day|daily)\b", low):
        return "once_daily", None, None, None
    return None, None, None, None


def parse_duration(line: str) -> Optional[int]:
    m = _SEVENTH_RE.search(line)
    if m:
        return int(m.group(1))
    m = _DURATION_RE.search(_PATTERN_RE.sub(" ", _STRENGTH_RE.sub(" ", line)))
    if not m:
        return None
    n, unit = int(m.group(1)), m.group(2).lower()
    if unit.startswith("w"):
        return n * 7
    if unit.startswith("m"):
        return n * 30
    return n


def parse_food(line: str) -> Optional[str]:
    low = line.lower()
    if re.search(r"\b(after|aft\.?)\s+(meals?|food|eating)\b|\bpc\b", low):
        return "after_food"
    if re.search(r"\b(before|bef\.?)\s+(meals?|food|eating)\b|\bac\b|empty stomach", low):
        return "before_food"
    if re.search(r"\bwith\s+(meals?|food)\b", low):
        return "with_food"
    return None


def _guess_name(rest: str) -> str:
    words = []
    stop_words = {
        "x", "for", "×", "od", "bd", "tds", "tid", "qid", "hs",
        "after", "before", "with", "po", "pr", "prn", "stat",
        "ttd", "sos", "daily", "once", "twice", "thrice",
        "morning", "night", "noon", "iv", "im", "sc",
    }

    for w in rest.split():
        cleaned = w.strip(".,;:()")
        if (
            re.match(r"^\d", cleaned)
            or _PATTERN_RE.match(cleaned)
            or cleaned.lower() in stop_words
        ):
            break
        words.append(cleaned)

    return " ".join(words[:3]).strip()


def _is_continuation(line: str) -> bool:
    return bool(
        not _FORM_RE.match(line)
        and (_PATTERN_RE.search(line) or parse_food(line) or _DURATION_RE.search(line) or _SEVENTH_RE.search(line))
        and not re.match(r"^[A-Za-z]{3,}\b(?!\s*(?:x|for|after|before|with|daily|days?))", line.strip())
    )


_GLUED_STRENGTH = re.compile(r"([A-Za-z]{2,})(\d{1,4}(?:[.,]\d+)?)\s*(mcg|mg|g|ml|iu)\b", re.IGNORECASE)


def _unglue_strength(line: str) -> str:
    """OCR often drops the space between a name and its strength ("Napa500 mg"): put it back."""
    return _GLUED_STRENGTH.sub(r"\1 \2 \3", line)


def parse_prescription_text(text: str, lookup: Lookup) -> ParseResult:
    lines = [_unglue_strength(l.strip()) for l in text.translate(BANGLA_DIGITS).translate(CIRCLED_DIGITS).replace("\r", "\n").split("\n")]
    lines = [l for l in lines if l]
    items: List[ParsedItem] = []
    unparsed: List[str] = []
    doctor: Optional[str] = None

    for line in lines:
        header = _HEADER_RE.match(line)
        if header and header.group(0).lower().startswith(("dr", "doctor")) and doctor is None:
            doctor = re.sub(r"^(?:dr\.?|doctor)\s*", "", line, flags=re.I).strip(" .:") or None
        if header:
            continue

        form_match = _FORM_RE.match(line)
        if not form_match and items and _is_continuation(line):
            _merge_detail(items[-1], line)
            continue

        body = line[form_match.end():] if form_match else _NUMBER_RE.sub("", line)
        name_body = re.sub(r"^\s*\d+(?:\.\d+)?\s*%\s*", "", body)
        name = _guess_name(name_body)
        detected_form = FORM_PREFIXES.get(form_match.group(1).lower()) if form_match else None

        # OCR may place the dosage form after the brand name.
        if not detected_form:
            trailing_form = re.search(r"\b(cream|soap|gel|ointment)\b", name, re.I)
            if trailing_form:
                detected_form = "topical"
                name = name[:trailing_form.start()].strip(" .,:;")

        strength_match = _STRENGTH_RE.search(body)
        strength = strength_match.group(0).strip() if strength_match else None
        percent_strength = re.search(r"\b\d+(?:\.\d+)?\s*%", body)
        if percent_strength:
            strength = percent_strength.group(0).strip()

        if not name or len(name) < 2:
            unparsed.append(line)
            continue
        candidates = lookup(name, strength)
        # Keep identifiable medicine entries even without a database match.
        has_medicine_evidence = bool(
            form_match or detected_form or candidates or strength
            or re.search(r"\b(ors|dextrose)\b", name, re.I)
            or re.search(r"\bsachets?\b", body, re.I)
        )
        if not has_medicine_evidence or not name:
            unparsed.append(line)
            continue

        item = ParsedItem(
            raw_line=line,
            name=name,
            form=detected_form,
            strength=strength,
        )
        _apply_candidates(item, candidates)
        _merge_detail(item, line)
        items.append(item)

    for item in items:
        _finalise(item)
    return ParseResult(items=items, unparsed_lines=unparsed, doctor_name=doctor)


def _apply_candidates(item: ParsedItem, candidates: List[Candidate]) -> None:
    item.candidates = candidates
    exact = [c for c in candidates if c.exact]
    if exact:
        wanted = item.strength.lower().replace(" ", "") if item.strength else None
        pool = [c for c in exact if wanted and c.strength_label and c.strength_label.lower().replace(" ", "") == wanted] or exact
        if len(pool) == 1 and (wanted is None or pool[0].strength_label is None or pool[0].strength_label.lower().replace(" ", "") == wanted):
            item.selected, item.match_status = pool[0], "matched"
        else:
            item.match_status = "uncertain"  # several strengths/products share this name
    elif candidates:
        item.match_status = "uncertain"  # only similar spellings were found


def _merge_detail(item: ParsedItem, line: str) -> None:
    freq, slots, dose, note = parse_frequency(line)
    if freq and item.frequency is None:
        item.frequency, item.custom_slots = freq, slots
    if dose and item.dose_amount is None:
        item.dose_amount = dose
    if note and note not in item.instructions:
        item.instructions.append(note)
    if item.duration_days is None:
        item.duration_days = parse_duration(line)
    if item.food_instruction is None:
        item.food_instruction = parse_food(line)
    if item.strength is None:
        m = _STRENGTH_RE.search(line)
        if m:
            item.strength = m.group(0).strip()


def _finalise(item: ParsedItem) -> None:
    uncertain = []
    if item.match_status != "matched":
        uncertain.append("name")
    if item.strength is None:
        uncertain.append("strength")
    if item.frequency is None:
        uncertain.append("frequency")
    if item.dose_amount is None:
        uncertain.append("dose")
    if item.duration_days is None:
        uncertain.append("duration")
    item.uncertain_fields = uncertain


def build_candidates_lookup(rows: Sequence[Dict], cutoff: float = 0.8) -> Lookup:
    """Lookup over brand rows: dict(brand_id, brand_name, strength_label, generic_name, manufacturer).

    Exact (case-insensitive) name matches come first; otherwise similar
    spellings (difflib) are suggested. Similar names are never auto-selected.
    """
    by_name: Dict[str, List[Dict]] = {}
    for r in rows:
        by_name.setdefault(r["brand_name"].lower(), []).append(r)
    names = list(by_name)

    def to_candidate(r: Dict, exact: bool) -> Candidate:
        return Candidate(r["brand_id"], r["brand_name"], r.get("strength_label"), r["generic_name"], r.get("manufacturer"), exact)

    def lookup(name: str, strength: Optional[str]) -> List[Candidate]:
        key = name.lower().strip()
        if key in by_name:
            return [to_candidate(r, True) for r in by_name[key]]
        close = difflib.get_close_matches(key, names, n=3, cutoff=cutoff)
        return [to_candidate(r, False) for c in close for r in by_name[c]]

    return lookup

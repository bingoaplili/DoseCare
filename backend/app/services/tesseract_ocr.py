"""
Optional second OCR engine: Tesseract, run on YOUR OWN backend (free, open source, Apache-2.0).
The photo is only sent to your own server, never to an outside service.

What it is good at: PRINTED Bengali and English text. What it is not: a reader of doctors' handwriting;
Tesseract is poor at handwriting, and Bengali handwriting is worse. Every result still goes through the
review screen, and low-confidence lines are marked so the user checks them.

Setup (macOS):  brew install tesseract tesseract-lang        (tesseract-lang adds Bengali = "ben")
If Tesseract or its Bengali data is missing, the endpoint says so instead of failing.
"""
import re
import shutil
import subprocess
import tempfile
from dataclasses import dataclass, field
from functools import lru_cache
from typing import Dict, List, Optional, Tuple

TIMEOUT_SECONDS = 60
LOW_CONFIDENCE = 60.0  # words below this (0-100) are reported as uncertain
_BENGALI = re.compile(r"[\u0980-\u09FF]")


@dataclass
class OcrLine:
    text: str
    confidence: float  # 0-100, mean of its words
    uncertain: bool


@dataclass
class OcrResult:
    available: bool
    text: str = ""
    lines: List[OcrLine] = field(default_factory=list)
    confidence: Optional[float] = None
    languages_used: str = ""
    bengali_available: bool = False
    has_bengali_text: bool = False
    message: str = ""


def has_bengali(text: str) -> bool:
    return bool(_BENGALI.search(text))


def parse_tsv(tsv: str) -> List[OcrLine]:
    """Tesseract TSV -> one OcrLine per visual line. Words with confidence -1 (no text) are skipped."""
    rows = tsv.splitlines()
    if not rows:
        return []
    header = rows[0].split("\t")
    try:
        idx = {name: header.index(name) for name in ("block_num", "par_num", "line_num", "conf", "text")}
    except ValueError:
        return []
    grouped: Dict[Tuple[str, str, str], List[Tuple[str, float]]] = {}
    order: List[Tuple[str, str, str]] = []
    for row in rows[1:]:
        cols = row.split("\t")
        if len(cols) <= idx["text"]:
            continue
        word = cols[idx["text"]].strip()
        try:
            conf = float(cols[idx["conf"]])
        except ValueError:
            continue
        if not word or conf < 0:
            continue
        key = (cols[idx["block_num"]], cols[idx["par_num"]], cols[idx["line_num"]])
        if key not in grouped:
            grouped[key] = []
            order.append(key)
        grouped[key].append((word, conf))
    lines: List[OcrLine] = []
    for key in order:
        words = grouped[key]
        mean = sum(c for _, c in words) / len(words)
        lines.append(OcrLine(" ".join(w for w, _ in words), round(mean, 1), mean < LOW_CONFIDENCE))
    return lines


@lru_cache(maxsize=1)
def installed_languages() -> Tuple[str, ...]:
    exe = shutil.which("tesseract")
    if not exe:
        return ()
    try:
        out = subprocess.run([exe, "--list-langs"], capture_output=True, text=True, timeout=15).stdout
    except (OSError, subprocess.SubprocessError):
        return ()
    return tuple(line.strip() for line in out.splitlines()[1:] if line.strip())


def choose_languages(installed: Tuple[str, ...]) -> str:
    wanted = [lang for lang in ("ben", "eng") if lang in installed]
    return "+".join(wanted)


def read_image(image: bytes) -> OcrResult:
    exe = shutil.which("tesseract")
    if not exe:
        return OcrResult(False, message="Tesseract is not installed on the server (brew install tesseract tesseract-lang).")
    installed = installed_languages()
    languages = choose_languages(installed)
    if not languages:
        return OcrResult(False, message="Tesseract has no English or Bengali language data installed.")
    with tempfile.NamedTemporaryFile(suffix=".img") as handle:
        handle.write(image)
        handle.flush()
        try:
            done = subprocess.run(
                [exe, handle.name, "stdout", "-l", languages, "--psm", "6", "--dpi", "300", "tsv"],
                capture_output=True, text=True, timeout=TIMEOUT_SECONDS,
            )
        except subprocess.TimeoutExpired:
            return OcrResult(False, languages_used=languages, message="Reading the photo took too long. Try a smaller photo.")
        except OSError:
            return OcrResult(False, message="Tesseract could not be started.")
    if done.returncode != 0:
        return OcrResult(False, languages_used=languages, message="Tesseract could not read this image.")
    lines = parse_tsv(done.stdout)
    text = "\n".join(line.text for line in lines)
    mean = round(sum(l.confidence for l in lines) / len(lines), 1) if lines else None
    note = ""
    if "ben" not in installed:
        note = "Bengali language data is not installed, so only English was read."
    return OcrResult(
        True, text=text, lines=lines, confidence=mean, languages_used=languages,
        bengali_available="ben" in installed, has_bengali_text=has_bengali(text), message=note,
    )

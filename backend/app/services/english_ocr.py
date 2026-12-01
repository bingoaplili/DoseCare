"""English prescription OCR: OCR.space Engine 3, PaddleOCR, then Tesseract."""

import json
import mimetypes
import tempfile
import urllib.error
import urllib.request

from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path
from typing import Any, List, Optional

from ..core.config import settings

LOW_CONFIDENCE = 60.0
OCR_SPACE_URL = "https://api.ocr.space/parse/image"


@dataclass
class OcrLine:
    text: str
    confidence: float
    uncertain: bool


@dataclass
class OcrResult:
    available: bool
    text: str = ""
    lines: List[OcrLine] = field(default_factory=list)
    confidence: Optional[float] = None
    languages_used: str = "en"
    bengali_available: bool = False
    has_bengali_text: bool = False
    message: str = ""
    engine: str = "OCR.space Engine 3"


def _finish(lines, engine, message="") -> OcrResult:
    text = "\n".join(line.text for line in lines)
    confidence = (
        round(sum(line.confidence for line in lines) / len(lines), 1)
        if lines else None
    )
    return OcrResult(
        available=bool(text.strip()),
        text=text,
        lines=lines,
        confidence=confidence,
        message=message,
        engine=engine,
    )


def _ocr_space(image: bytes) -> OcrResult:
    api_key = settings.OCR_SPACE_API_KEY.strip()
    if not api_key:
        raise RuntimeError("OCR_SPACE_API_KEY is not configured.")

    boundary = "----DoseCareOCRSpaceBoundary"
    filename = "prescription.jpg"
    mime = "image/jpeg"

    fields = {
        "language": "eng",
        "OCREngine": "3",
        "isOverlayRequired": "true",
        "detectOrientation": "true",
        "scale": "true",
    }

    parts = []
    for name, value in fields.items():
        parts.extend([
            f"--{boundary}\r\n".encode(),
            f'Content-Disposition: form-data; name="{name}"\r\n\r\n'.encode(),
            value.encode(),
            b"\r\n",
        ])

    parts.extend([
        f"--{boundary}\r\n".encode(),
        f'Content-Disposition: form-data; name="file"; filename="{filename}"\r\n'.encode(),
        f"Content-Type: {mime}\r\n\r\n".encode(),
        image,
        b"\r\n",
        f"--{boundary}--\r\n".encode(),
    ])

    request = urllib.request.Request(
        OCR_SPACE_URL,
        data=b"".join(parts),
        headers={
            "apikey": api_key,
            "Content-Type": f"multipart/form-data; boundary={boundary}",
        },
        method="POST",
    )

    try:
        with urllib.request.urlopen(request, timeout=90) as response:
            payload = json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")[:300]
        raise RuntimeError(f"OCR.space HTTP {exc.code}: {detail}") from exc
    except Exception as exc:
        raise RuntimeError(f"OCR.space request failed: {str(exc)[:240]}") from exc

    if payload.get("IsErroredOnProcessing"):
        error = payload.get("ErrorMessage") or payload.get("ErrorDetails") or "Processing failed."
        raise RuntimeError(f"OCR.space: {error}")

    parsed = payload.get("ParsedResults") or []
    if not parsed:
        raise RuntimeError("OCR.space returned no parsed results. Check the image and API quota.")

    parsed_text = "\n".join(
        str(item.get("ParsedText") or "").strip()
        for item in parsed
        if str(item.get("ParsedText") or "").strip()
    )

    lines = []
    for item in parsed:
        overlay = item.get("TextOverlay") or {}
        for row in overlay.get("Lines") or []:
            words = row.get("Words") or []
            text = str(row.get("LineText") or "").strip()
            if not text:
                text = " ".join(str(w.get("WordText") or "") for w in words).strip()
            if not text:
                continue
            scores = []
            for word in words:
                try:
                    scores.append(float(word.get("WordConf")))
                except (TypeError, ValueError):
                    pass
            confidence = round(sum(scores) / len(scores), 1) if scores else 0.0
            lines.append(OcrLine(text, confidence, confidence < LOW_CONFIDENCE))

    if not lines and parsed_text:
        lines = [
            OcrLine(line.strip(), 0.0, True)
            for line in parsed_text.splitlines()
            if line.strip()
        ]

    if not lines:
        raise RuntimeError("OCR.space did not recognise readable text.")

    return _finish(lines, "OCR.space Engine 3")


@lru_cache(maxsize=1)
def _paddle_engine():
    from paddleocr import PaddleOCR
    return PaddleOCR(
        lang="en",
        use_doc_orientation_classify=True,
        use_doc_unwarping=True,
        use_textline_orientation=True,
    )


def _result_dict(item: Any) -> dict:
    data = getattr(item, "json", None)
    if callable(data):
        data = data()
    if data is None and isinstance(item, dict):
        data = item
    if not isinstance(data, dict):
        return {}
    if isinstance(data.get("res"), dict):
        return data["res"]
    return data


def parse_paddle_results(results) -> List[OcrLine]:
    lines = []
    for item in results or []:
        data = _result_dict(item)
        texts = data.get("rec_texts") or []
        scores = data.get("rec_scores") or []
        for index, text in enumerate(texts):
            text = str(text).strip()
            if not text:
                continue
            try:
                score = float(scores[index]) if index < len(scores) else 0.0
            except (TypeError, ValueError):
                score = 0.0
            confidence = round(max(0.0, min(100.0, score * 100)), 1)
            lines.append(OcrLine(text, confidence, confidence < LOW_CONFIDENCE))
    return lines


def _read_paddle(image: bytes) -> OcrResult:
    with tempfile.NamedTemporaryFile(suffix=".jpg") as handle:
        handle.write(image)
        handle.flush()
        results = _paddle_engine().predict(handle.name)
    lines = parse_paddle_results(results)
    if not lines:
        raise RuntimeError("PaddleOCR returned no readable text.")
    return _finish(lines, "PaddleOCR")


def _read_tesseract(image: bytes) -> OcrResult:
    from .tesseract_ocr import read_image as read_tesseract
    result = read_tesseract(image)
    if not result.available or not result.text.strip():
        raise RuntimeError("Tesseract returned no readable text.")
    return _finish(result.lines, "Tesseract fallback")


def read_image(image: bytes) -> OcrResult:
    """Try OCR.space Engine 3, then local PaddleOCR, then Tesseract."""
    errors = []

    for name, reader in (
        ("OCR.space Engine 3", _ocr_space),
        ("PaddleOCR", _read_paddle),
        ("Tesseract", _read_tesseract),
    ):
        try:
            result = reader(image)
            if result.available and result.text.strip():
                if errors:
                    result.message = "Earlier OCR service unavailable; fallback used. " + result.message
                return result
        except Exception as exc:
            errors.append(f"{name}: {str(exc)[:220]}")

    return OcrResult(
        available=False,
        message="All OCR engines failed. " + " | ".join(errors),
        engine="Unavailable",
    )

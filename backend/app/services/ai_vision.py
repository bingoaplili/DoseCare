"""
Optional AI fallback for unreadable prescriptions (Week 11). OFF by default.

* DoseCare's scanner works without any AI: the phone reads the photo with
  on-device OCR and only text reaches the server.
* An AI provider can be plugged in later by implementing VisionTextProvider and
  returning it from get_provider(). The provider would read its API key from the
  SERVER's environment (never from the app or the source code).
* Whatever an AI returns is only TEXT. It goes through the same parser and the
  same review screen as OCR text, so it is never trusted automatically.
"""
import os
from typing import Optional


class VisionTextProvider:
    """Reads text from a prescription image. Subclass and implement extract_text."""

    name = "none"

    def extract_text(self, image_bytes: bytes, content_type: str) -> str:  # pragma: no cover - interface
        raise NotImplementedError


def get_provider() -> Optional[VisionTextProvider]:
    """No provider ships with DoseCare. Return one here once an API and its
    terms of use have been chosen. PRESCRIPTION_AI_PROVIDER names it."""
    _ = os.getenv("PRESCRIPTION_AI_PROVIDER")  # reserved for the future provider registry
    return None

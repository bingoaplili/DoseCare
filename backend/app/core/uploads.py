"""Helpers for raw-body file uploads and downloads (no extra packages needed)."""
from fastapi import Request, Response

from ..services.errors import CareError
from ..services.file_service import MAX_BYTES


async def read_limited_body(request: Request) -> bytes:
    """Reads the request body, stopping early if it is over the 10 MB limit."""
    declared = request.headers.get("content-length")
    if declared and declared.isdigit() and int(declared) > MAX_BYTES:
        raise CareError("This file is larger than 10 MB. Please choose a smaller file.", 413)
    chunks = []
    size = 0
    async for chunk in request.stream():
        size += len(chunk)
        if size > MAX_BYTES:
            raise CareError("This file is larger than 10 MB. Please choose a smaller file.", 413)
        chunks.append(chunk)
    return b"".join(chunks)


def file_response(data: bytes, content_type: str, filename: str) -> Response:
    safe = filename.encode("ascii", "ignore").decode().replace('"', "") or "file"
    return Response(
        content=data,
        media_type=content_type,
        headers={
            "Content-Disposition": f'inline; filename="{safe}"',
            "Cache-Control": "private, max-age=300",
            "X-Content-Type-Options": "nosniff",
        },
    )

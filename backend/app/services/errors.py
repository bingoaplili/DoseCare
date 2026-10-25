"""A small error type the service layer raises; main.py turns it into a
JSON response such as {"detail": "..."} with the right HTTP status."""


class CareError(Exception):
    def __init__(self, message: str, status_code: int = 400) -> None:
        super().__init__(message)
        self.message = message
        self.status_code = status_code

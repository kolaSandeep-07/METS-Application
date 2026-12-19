"""Provider contract for METS face verification.

The default implementation intentionally fails closed. Do not treat face detection,
a client-side button, or a client-supplied boolean as identity verification.
"""
from dataclasses import dataclass
from fastapi import HTTPException, status


@dataclass
class FaceVerificationResult:
    matched: bool
    confidence: float | None = None
    liveness_passed: bool = False


class FaceVerificationProvider:
    def verify(self, reference_image: bytes, probe_image: bytes) -> FaceVerificationResult:
        raise NotImplementedError


def get_face_provider() -> FaceVerificationProvider:
    # Configure a vetted recognition + presentation-attack/liveness provider
    # before enabling attendance decisions. No provider is configured yet.
    raise HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail="Face verification is not configured. Attendance face verification is disabled.",
    )

"""Face verification API.

This endpoint is a fail-closed integration contract only. It does not store
biometric images or claim a match until a real provider is configured.
"""
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from app.core.dependencies import get_current_user

router = APIRouter(prefix="/face", tags=["Face Verification"])


@router.get("/status")
def face_verification_status():
    return {
        "enabled": False,
        "provider_configured": False,
        "message": "Face verification is not configured yet."
    }


@router.post("/verify")
async def verify_face(
    reference_image: UploadFile = File(...),
    selfie_image: UploadFile = File(...),
    current_user=Depends(get_current_user),
):
    # Read only to enforce upload limits; never persist raw biometric images.
    max_bytes = 5 * 1024 * 1024
    for image in (reference_image, selfie_image):
        if image.content_type not in {"image/jpeg", "image/png", "image/webp"}:
            raise HTTPException(
                status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
                detail="Upload a JPEG, PNG, or WEBP image."
            )
        content = await image.read(max_bytes + 1)
        if len(content) > max_bytes:
            raise HTTPException(
                status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
                detail="Each image must be 5 MB or smaller."
            )
        if not content:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Uploaded image is empty."
            )

    # Fail closed: no provider is configured, so no attendance/login decision
    # can be based on this request.
    raise HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail="Face verification is not configured. No match was performed."
    )

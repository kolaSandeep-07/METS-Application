"""Private visit-evidence storage adapters.

Local storage is intended for development. S3 storage uses the AWS SDK's
standard credential chain (instance/task role or environment credentials);
the bucket must remain private.
"""
from functools import lru_cache
import os
from pathlib import Path

import boto3


class StorageConfigurationError(RuntimeError):
    pass


class LocalEvidenceStorage:
    def __init__(self):
        self.root = Path(__file__).resolve().parents[2] / "uploads"

    def _path(self, key: str) -> Path:
        candidate = (self.root / key).resolve()
        if candidate == self.root.resolve() or self.root.resolve() not in candidate.parents:
            raise ValueError("Invalid evidence object key")
        return candidate

    def save(self, key: str, content: bytes, content_type: str) -> None:
        path = self._path(key)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)

    def read(self, key: str) -> bytes:
        path = self._path(key)
        if not path.is_file():
            raise FileNotFoundError("Evidence file is missing")
        return path.read_bytes()

    def delete(self, key: str) -> None:
        self._path(key).unlink(missing_ok=True)


class S3EvidenceStorage:
    def __init__(self):
        self.bucket = os.getenv("AWS_S3_BUCKET", "").strip()
        if not self.bucket:
            raise StorageConfigurationError(
                "AWS_S3_BUCKET is required when EVIDENCE_STORAGE_BACKEND=s3"
            )
        self.client = boto3.client(
            "s3",
            region_name=os.getenv("AWS_REGION") or None,
            endpoint_url=os.getenv("AWS_S3_ENDPOINT_URL") or None,
        )
        self.encryption = os.getenv("AWS_S3_SERVER_SIDE_ENCRYPTION", "AES256").strip()

    def save(self, key: str, content: bytes, content_type: str) -> None:
        args = {
            "Bucket": self.bucket,
            "Key": key,
            "Body": content,
            "ContentType": content_type,
        }
        if self.encryption:
            args["ServerSideEncryption"] = self.encryption
        if self.encryption == "aws:kms":
            kms_key_id = os.getenv("AWS_S3_KMS_KEY_ID", "").strip()
            if kms_key_id:
                args["SSEKMSKeyId"] = kms_key_id
        self.client.put_object(**args)

    def read(self, key: str) -> bytes:
        result = self.client.get_object(Bucket=self.bucket, Key=key)
        return result["Body"].read()

    def delete(self, key: str) -> None:
        self.client.delete_object(Bucket=self.bucket, Key=key)


@lru_cache(maxsize=1)
def get_evidence_storage():
    backend = os.getenv("EVIDENCE_STORAGE_BACKEND", "local").strip().lower()
    if backend == "local":
        return LocalEvidenceStorage()
    if backend == "s3":
        return S3EvidenceStorage()
    raise StorageConfigurationError(
        "EVIDENCE_STORAGE_BACKEND must be either 'local' or 's3'"
    )

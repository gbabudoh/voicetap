from minio import Minio
from minio.error import S3Error
import uuid
from typing import Optional
from io import BytesIO

from app.config import get_settings

settings = get_settings()


class StorageService:
    def __init__(self):
        self.client = None
        self.bucket = settings.minio_bucket
        self._initialized = False
    
    def _init_client(self):
        """Lazy initialization of MinIO client."""
        if self._initialized:
            return
        try:
            self.client = Minio(
                settings.minio_endpoint,
                access_key=settings.minio_access_key,
                secret_key=settings.minio_secret_key,
                secure=settings.minio_use_ssl
            )
            self._ensure_bucket()
            self._initialized = True
        except Exception as e:
            print(f"MinIO init error: {e}")
    
    def _ensure_bucket(self):
        """Create bucket if it doesn't exist."""
        if not self.client:
            return
        try:
            if not self.client.bucket_exists(self.bucket):
                self.client.make_bucket(self.bucket)
                print(f"Created bucket: {self.bucket}")
        except S3Error as e:
            print(f"MinIO bucket error: {e}")
    
    async def upload_audio(self, file_data: bytes, content_type: str = "audio/wav") -> Optional[str]:
        """Upload audio file to MinIO and return URL."""
        self._init_client()
        if not self.client:
            return None
        try:
            file_id = str(uuid.uuid4())
            extension = "wav" if "wav" in content_type else "m4a"
            key = f"taps/{file_id}.{extension}"
            
            self.client.put_object(
                self.bucket,
                key,
                BytesIO(file_data),
                length=len(file_data),
                content_type=content_type
            )
            
            url = self.client.presigned_get_object(
                self.bucket,
                key,
                expires=86400
            )
            return url
        except S3Error as e:
            print(f"MinIO upload error: {e}")
            return None
    
    async def delete_audio(self, key: str) -> bool:
        """Delete audio file from MinIO."""
        self._init_client()
        if not self.client:
            return False
        try:
            self.client.remove_object(self.bucket, key)
            return True
        except S3Error as e:
            print(f"MinIO delete error: {e}")
            return False
    
    async def get_presigned_url(self, key: str, expires_in: int = 3600) -> Optional[str]:
        """Get presigned URL for existing file."""
        self._init_client()
        if not self.client:
            return None
        try:
            return self.client.presigned_get_object(
                self.bucket,
                key,
                expires=expires_in
            )
        except S3Error as e:
            print(f"MinIO presigned URL error: {e}")
            return None


storage_service = StorageService()

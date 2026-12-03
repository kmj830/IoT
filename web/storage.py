import os
import datetime
from google.cloud import storage
from dotenv import load_dotenv

load_dotenv()

GCS_BUCKET_NAME = os.getenv("GCS_BUCKET_NAME", "dogmate-0830")
GCP_PROJECT_ID = os.getenv("GCP_PROJECT_ID", "dogmate-0830")

_client = None

def get_storage_client():
    global _client
    if _client is not None:
        return _client
    
    cred_path = os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
    if cred_path:
        if not os.path.isabs(cred_path):
            cred_path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), cred_path)
        if os.path.exists(cred_path):
            _client = storage.Client.from_service_account_json(cred_path)
    if _client is None:
        # 서비스 계정 ADC(기본 자격 증명)로 자동 인증
        _client = storage.Client(project=GCP_PROJECT_ID)
    
    return _client

USE_GCS = os.getenv("USE_GCS", "false").lower() == "true"
LOCAL_STORAGE_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "static", "uploads")
os.makedirs(LOCAL_STORAGE_DIR, exist_ok=True)


def upload_bytes_to_gcs(data: bytes, destination_blob_name: str, content_type: str = "image/jpeg") -> str:
    """
    바이트 데이터를 로컬 스토리지(web/static/uploads)에 기본 저장하고 blob 경로를 반환합니다.
    USE_GCS=true 환경 변수가 활성화된 경우에만 GCS 업로드를 우선 시도하고 실패 시 로컬로 폴백합니다.
    """
    if USE_GCS:
        try:
            client = get_storage_client()
            bucket = client.bucket(GCS_BUCKET_NAME)
            blob = bucket.blob(destination_blob_name)
            blob.upload_from_string(data, content_type=content_type)
            return destination_blob_name
        except Exception as e:
            print(f"[Storage Warning] GCS 업로드 실패, 로컬 저장소로 폴백: {e}")

    local_path = os.path.join(LOCAL_STORAGE_DIR, destination_blob_name)
    os.makedirs(os.path.dirname(local_path), exist_ok=True)
    with open(local_path, "wb") as f:
        f.write(data)
    return destination_blob_name


def download_blob_bytes(blob_name: str) -> bytes:
    """로컬 스토리지(또는 USE_GCS=true 시 GCS)에서 오브젝트 바이트를 반환합니다."""
    local_path = os.path.join(LOCAL_STORAGE_DIR, blob_name)
    if os.path.exists(local_path):
        with open(local_path, "rb") as f:
            return f.read()

    if USE_GCS:
        try:
            client = get_storage_client()
            bucket = client.bucket(GCS_BUCKET_NAME)
            blob = bucket.blob(blob_name)
            return blob.download_as_bytes()
        except Exception:
            pass

    from hardware.camera import generate_simulated_pet_image
    return generate_simulated_pet_image(event_type="bark")


def generate_signed_url(blob_name: str, expiration_minutes: int = 15) -> str:
    """
    반려견 캡처 사진 URL을 생성합니다. 백엔드 보안 스트리밍 프록시(/api/v1/app/photos/)로 라우팅합니다.
    """
    if not blob_name:
        return ""
    if blob_name.startswith("http://") or blob_name.startswith("https://"):
        return blob_name

    clean_blob = blob_name.lstrip('/')
    base_url = os.getenv("API_BASE_URL", "https://acetone-suffocate-uncombed.ngrok-free.dev").rstrip('/')
    return f"{base_url}/api/v1/app/photos/{clean_blob}"


def check_storage_health() -> bool:
    """로컬 스토리지 디렉터리 쓰기 가능 여부 확인 (USE_GCS=true 시 GCS 버킷 점검)"""
    if USE_GCS:
        try:
            client = get_storage_client()
            bucket = client.bucket(GCS_BUCKET_NAME)
            _ = list(client.list_blobs(bucket, max_results=1))
            return True
        except Exception as e:
            print(f"[GCS HealthCheck Error] {e}")
            return False

    try:
        os.makedirs(LOCAL_STORAGE_DIR, exist_ok=True)
        return os.path.isdir(LOCAL_STORAGE_DIR) and os.access(LOCAL_STORAGE_DIR, os.W_OK)
    except Exception as e:
        print(f"[Local Storage HealthCheck Error] {e}")
        return False

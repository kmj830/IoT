# ☁️ 멍메이트(DogMate) IoT 백엔드 아키텍처 및 시스템 설계 명세서

> **과목**: 국립금오공과대학교 2026-2 IoT기초설계  
> **팀원**: 김민중 (프론트엔드·백엔드·AI), 김영재 (하드웨어·외함·PPT·발표)  
> **인프라**: Flask RESTX (ngrok HTTPS 터널링) + Supabase (PostgreSQL 15) + 로컬 미디어 스토리지(GCS 선택 연동) + Firebase FCM  
> **운영 비용**: **월 0원 (100% Free-Tier Zero-Cost 설계)**  
> **문서 버전**: v3.0 (최종 구현 동기화본, 2026-12-03)

---

## 1. 백엔드 설계 개요 및 원칙

* **월 0원 무과금 아키텍처**: Supabase 무료 플랜(PostgreSQL 15, 500MB), Firebase FCM(무제한 푸시), 로컬 Flask API 서버 + ngrok HTTPS 터널링 조합으로 학기 내내 추가 과금 없이 안정적인 외부 접속(LTE/5G) 지원
* **3-Tier 계층 분리**: 라즈베리파이 3B(1GB RAM)는 센서 수집과 경량 TFLite AI 추론에 집중하고, DB 적재·이벤트 조회·푸시 알림·미디어 서빙은 백엔드가 전담
* **로컬 우선 미디어 스토리지**: [`web/storage.py`](../web/storage.py)는 기본으로 로컬 디렉터리(`web/static/uploads/`)에 사진·음성을 즉시 저장하고 `/api/v1/app/photos/<blob>` 프록시로 서빙하며, 환경변수 `USE_GCS=true` 설정 시 Google Cloud Storage 연동으로 전환 가능
* **Swagger OpenAPI 자동 문서화**: `flask-restx` 기반 `/docs` 인터랙티브 API 명세서 제공

---

## 2. 전체 3-Tier 시스템 계층 구조

```text
[Client Layer] 보호자 iOS 앱 (SwiftUI, iOS 17+, 2초 폴링) / 웹 모니터링 대시보드 (GET /)
       ↕ (HTTPS REST API + Firebase FCM 긴급 푸시)
+=========================================================================================+
|  Backend & Cloud Infrastructure (Zero-Cost Architecture)                                |
|  ├── [API Server]    Flask + Flask-RESTX + CORS (Port 5001, ngrok HTTPS 터널링, /docs)   |
|  ├── [Database]      Supabase Managed PostgreSQL 15 (시계열 텔레메트리·이벤트·명령 큐)    |
|  ├── [Media Storage] 로컬 스토리지 (web/static/uploads) + /api/v1/app/photos/ 프록시     |
|  │                   *(USE_GCS=true 설정 시 Google Cloud Storage 버킷 연동 지원)*        |
|  └── [Push Service]  Firebase Cloud Messaging (FCM Topic: dogmate_<device_id>)          |
+=========================================================================================+
       ↕ (Outbound HTTPS REST: 3초 텔레메트리 / 2초 명령 폴링 / 이벤트 Multipart 업로드)
[Edge Device Layer] Raspberry Pi 3 Model B + GrovePi+ (systemd: dogmate.service)
       ├── 🧠 Audio AI    : Google YAMNet-TFLite (3.9MB, 16kHz 0.975s 오디오 짖음 판별)
       ├── 👁️ Vision AI   : COCO SSD MobileNet v1 TFLite (4.0MB, 현관문 ROI 강아지 탐지)
       ├── 📷 Camera/Mic  : USB 웹캠 + 내장 마이크 (캡처 및 16kHz 녹음)
       ├── 🌡️ Sensors     : 사운드(A0), 조도(A1), 온습도 DHT11(D3), 초음파(D4)
       └── ⚙️ Actuators   : SG-90 서보모터(BCM GPIO 23, pigpio), 3.5mm 스피커, LED(D7)
```

---

## 3. 컴포넌트별 비용 검증

| 컴포넌트 | 선정 기술 / 서비스 | 비용 조건 | 월 운영 비용 |
| :--- | :--- | :--- | :---: |
| **API Server** | Flask + ngrok HTTPS Tunnel | 로컬 호스팅 + ngrok 무료 플랜 | **0원** |
| **Database** | Supabase PostgreSQL 15 | 500MB 무료 플랜 | **0원** |
| **Media Storage** | 로컬 스토리지 (`web/static/uploads`) | 로컬 디스크 (선택적 GCS Free Tier) | **0원** |
| **Push Messaging** | Firebase Cloud Messaging (FCM) | 무제한 푸시 알림 무료 | **0원** |
| **Edge Runtime** | Raspberry Pi 3B + TFLite | 온디바이스 추론 | **0원** |

---

## 4. 엔드투엔드(E2E) 데이터 처리 파이프라인

### ① 엣지 → 백엔드: 센서 텔레메트리 및 이상행동 업로드
1. **실시간 텔레메트리 (3초 주기)**: `POST /api/v1/devices/telemetry`로 온습도·조도·간식 잔여량을 전송 → `devices` 하트비트 갱신 + `sensor_telemetry` 시계열 적재
2. **이상 짖음 & 현관문 ROI 이벤트**:
   - 사운드 센서(`A0`) `≥ 65 dB` 감지 → USB 마이크 1초 녹음 → **YAMNet TFLite** 추론 (`≥ 0.35` 확정)
   - 웹캠 스냅샷 촬영 → **SSD MobileNet TFLite**로 `DOORWAY_ROI_BOX` 내 강아지(`≥ 0.40`) 여부 판별 및 바운딩박스 렌더링
   - `POST /api/v1/devices/events/bark` 멀티파트 업로드 → 미디어 저장 + `bark_events` 기록 + **FCM 푸시** 발송 (`BARK_ALERT` 또는 `DOORWAY_ALERT`)

### ② 앱 → 백엔드 → 엣지: 원격 제어 명령 큐 & ACK 루프
1. **원격 간식 급여**: 앱에서 `POST /api/v1/app/feed` 호출 → `device_commands`(`FEED_TREAT`, `pending`) 및 `feed_logs` 적재
2. **Push-to-Talk 음성 송출**: 앱에서 `POST /api/v1/app/voice`로 녹음 파일 업로드 → 미디어 저장 후 `device_commands`(`PLAY_VOICE`, `pending`) 적재
3. **라즈베리파이 폴링 & 실행**: 2초마다 `GET /api/v1/devices/commands/pending` 조회(`pending → sent`) → 서보모터(`2.0초` 개방) 또는 3.5mm 스피커 실행 → `POST /api/v1/devices/commands/ack`로 `completed`/`failed` 보고

---

## 5. 데이터베이스 스키마 (PostgreSQL 15 on Supabase)

```sql
-- 1. 디바이스 등록 및 온라인 상태 관리
CREATE TABLE devices (
    device_id VARCHAR(64) PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    owner_email VARCHAR(100) NOT NULL,
    status VARCHAR(16) DEFAULT 'offline',
    last_heartbeat TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. 환경 센서 시계열 텔레메트리
CREATE TABLE sensor_telemetry (
    id BIGSERIAL PRIMARY KEY,
    device_id VARCHAR(64) REFERENCES devices(device_id) ON DELETE CASCADE,
    timestamp TIMESTAMPTZ DEFAULT NOW(),
    temperature REAL,
    humidity REAL,
    light_level INT,
    treat_percent INT
);
CREATE INDEX idx_telemetry_device_time ON sensor_telemetry (device_id, timestamp DESC);

-- 3. 이상 짖음 / 현관문 배회 이벤트 및 사진 경로
CREATE TABLE bark_events (
    id BIGSERIAL PRIMARY KEY,
    device_id VARCHAR(64) REFERENCES devices(device_id) ON DELETE CASCADE,
    timestamp TIMESTAMPTZ DEFAULT NOW(),
    sound_db INT,
    confidence REAL,
    gcs_image_url TEXT,
    is_resolved BOOLEAN DEFAULT FALSE
);
CREATE INDEX idx_bark_events_device ON bark_events (device_id, timestamp DESC);

-- 4. 원격 제어 명령 큐 (FEED_TREAT / PLAY_VOICE)
CREATE TABLE device_commands (
    id BIGSERIAL PRIMARY KEY,
    device_id VARCHAR(64) REFERENCES devices(device_id) ON DELETE CASCADE,
    command_type VARCHAR(32) NOT NULL,
    payload JSONB DEFAULT '{}'::jsonb,
    status VARCHAR(16) DEFAULT 'pending', -- pending -> sent -> completed / failed
    created_at TIMESTAMPTZ DEFAULT NOW(),
    executed_at TIMESTAMPTZ
);

-- 5. 간식 급여 감사 로그
CREATE TABLE feed_logs (
    id BIGSERIAL PRIMARY KEY,
    device_id VARCHAR(64) REFERENCES devices(device_id) ON DELETE CASCADE,
    timestamp TIMESTAMPTZ DEFAULT NOW(),
    trigger_type VARCHAR(20) DEFAULT 'manual',
    status VARCHAR(20) DEFAULT 'requested'
);
```

---

## 6. REST API 엔드포인트 요약

전체 상세 스펙은 서버 실행 후 `GET /docs` (Swagger UI) 또는 [`docs/for_frontend/API_SPECIFICATION.md`](./for_frontend/API_SPECIFICATION.md)에서 확인할 수 있습니다.

| 구분 | 메서드 | 엔드포인트 | 주요 기능 |
| :---: | :---: | :--- | :--- |
| **Health** | `GET` | `/health`, `/api/v1/health` | 서버 생존 확인 및 DB·스토리지 상태 점검 |
| **Device** | `POST` | `/api/v1/devices/telemetry` | 환경 센서 텔레메트리 적재 + 하트비트 갱신 |
| **Device** | `POST` | `/api/v1/devices/heartbeat` | 디바이스 생존 신호 갱신 |
| **Device** | `POST` | `/api/v1/devices/events/bark` | 짖음/현관문 이벤트 사진 업로드 + FCM 푸시 트리거 |
| **Device** | `GET` | `/api/v1/devices/commands/pending` | 미실행 원격 명령 조회 (`pending → sent`) |
| **Device** | `POST` | `/api/v1/devices/commands/ack` | 명령 실행 완료 보고 (`completed`/`failed`) |
| **App** | `GET` | `/api/v1/app/status` | 디바이스 온라인 여부(90초 기준)·최신 센서·최근 이벤트 조회 |
| **App** | `GET` | `/api/v1/app/events` | 최근 이상행동(짖음/`doorway`) 목록 및 사진 URL 조회 |
| **App** | `GET` | `/api/v1/app/telemetry/history` | 차트 시각화용 센서 시계열 히스토리 조회 (`NaN` 필터링) |
| **App** | `POST` | `/api/v1/app/feed` | 원격 간식 투출 명령 등록 |
| **App** | `POST` | `/api/v1/app/voice` | 보호자 위로 음성 업로드 및 스피커 재생 명령 등록 |
| **Media** | `GET` | `/api/v1/app/photos/<blob_name>` | 캡처 사진 및 음성 파일 보안 스트리밍 프록시 |
| **Web** | `GET` | `/` | 웹 모니터링 대시보드 |

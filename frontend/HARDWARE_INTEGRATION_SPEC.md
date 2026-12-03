# 🐶 DogMate 하드웨어-백엔드 연동 명세서 (Hardware-to-Backend Integration Spec)
> **대상**: 백엔드 개발 AI 및 백엔드 엔지니어  
> **목적**: 라즈베리파이 3B+ 엣지 클라이언트(`hardware/client.py`)와 클라우드 백엔드(Flask / 백엔드 서버(ngrok)) 간의 데이터 교환 규격, 주기, 페이로드 명세 안내

---

## 1. 하드웨어 디바이스 개요 (Device Overview)

* **디바이스 ID (`device_id`)**: `dogmate-rpi3b-01` (기본값, `.env`로 변경 가능)
* **하드웨어 사양**: Raspberry Pi 3B+ (Debian 11 Bullseye 32-bit armv7l) + GrovePi+ 쉴드
* **네트워크 연동 방식**: 
  * 라즈베리파이가 백엔드 서버(`https://acetone-suffocate-uncombed.ngrok-free.dev`)로 **Outbound HTTP REST / Polling** 방식으로 통신합니다. (포트포워딩, 고정 공인 IP 불필요)
* **타임아웃 설정**: 백엔드 서버(ngrok) 컨테이너 콜드 스타트(Cold Start)를 고려하여 하드웨어 클라이언트는 기본 **12초 타임아웃**으로 요청합니다.

---

## 2. 하드웨어 핀 및 센서/액추에이터 사양

| 포트/핀 | 센서/부품명 | 데이터 타입 / 범위 | 역할 및 동작 설명 |
|:---:|:---|:---|:---|
| **D3** | Grove DHT11 온습도 센서 | `temperature`: 실수(℃)<br>`humidity`: 실수(%) | 실내 온습도 수집 (0.0 또는 NaN 필터링 및 보정 내장) |
| **A1** | Grove 조도 센서 | `light_level`: 정수(0~1023 Lux) | 실내 조도 수집. **150 Lux 이하** 시 야간 안심 LED 자동 점등 |
| **A0** | Grove 사운드 센서 | `sound_db`: 정수(30~100 dB) | 실내 소음 측정. **70 dB 초과** 시 짖음 경보 트리거 |
| **D4** | Grove 초음파 거리 센서 | `treat_percent`: 정수(0~100%) | 4cm(100% 가득 참) ~ 20cm(0% 비어있음) 거리 기반 잔여량 환산 |
| **D5** | SG-90 서보모터 | 원격 명령 `FEED_TREAT` 수신 시 | 간식 배출구 180도 회전 후 원위치 복귀 (미연결 시 가상 완료) |
| **D6** | Grove 부저 (Buzzer) | 원격 명령 / 경보 시 | 알림 비프음(0.2s) 출력 |
| **D7** | Grove LED 모듈 | 상태 표시 및 야간 조명 | 이벤트 발생 시 점멸, 야간 조도(<150 Lux) 시 자동 점등 |
| **AUX** | 3.5mm 스피커 | 원격 명령 `PLAY_VOICE` 수신 시 | 음성 WAV 파일 다운로드 후 은은한 저음량(PCM 25%)으로 스피커 재생 |
| **CAM** | 웹캠 / PiCamera | 이벤트 감지 시 | 이상 짖음/배회 감지 시 현장 JPEG 스냅샷 캡처 및 업로드 |

---

## 3. 백엔드 연동 API 규격 (API Endpoints & Contracts)

하드웨어 클라이언트(`client.py`)는 백엔드의 아래 **4개 REST 엔드포인트**를 호출합니다.

### 3.1. 텔레메트리 주기 전송 (Telemetry Push)
라즈베리파이가 수집한 환경 센서 데이터를 백엔드로 적재합니다.

* **호출 주기**: **30초** 마다 정기 호출 (`TELEMETRY_INTERVAL_SEC = 30`) + 간식 급여 직후 즉시 1회 호출
* **Method**: `POST`
* **Path**: `/api/v1/devices/telemetry`
* **Headers**: `Content-Type: application/json`
* **Request Body (JSON)**:
```json
{
  "device_id": "dogmate-rpi3b-01",
  "temperature": 23.8,
  "humidity": 50.5,
  "light_level": 158,
  "treat_percent": 85
}
```
* **Expected Response**:
  * Status: `200 OK` 또는 `201 Created`
  * Body: `{"status": "success"}`

---

### 3.2. 원격 명령 대기열 폴링 (Command Polling)
스마트폰(iOS) 앱에서 요청한 원격 제어 명령(간식 투출, 음성 재생)이 있는지 백엔드 큐를 조회합니다.

* **호출 주기**: **3초** 마다 주기적 폴링 (`COMMAND_POLL_INTERVAL_SEC = 3`)
* **Method**: `GET`
* **Path**: `/api/v1/devices/commands/pending?device_id=dogmate-rpi3b-01`
* **Expected Response**:
  * Status: `200 OK`
  * Body (JSON Array): 대기 중인 명령 목록 (없을 경우 빈 배열 `[]`)
```json
[
  {
    "id": 105,
    "command_type": "FEED_TREAT",
    "payload": {
      "amount": 1
    }
  },
  {
    "id": 106,
    "command_type": "PLAY_VOICE",
    "payload": {
      "voice_url": "/api/v1/app/photos/voices/dogmate-rpi3b-01/sample.wav"
    }
  }
]
```
> **참고**: `PLAY_VOICE`의 `voice_url`이 상대 경로(`/api/...`)로 내려오면 하드웨어 클라이언트가 자동으로 백엔드 호스트 주소를 붙여서 다운로드 후 스피커로 재생합니다. 절대 URL(`https://...`)도 정상 지원됩니다.

---

### 3.3. 명령 실행 완료 보고 (Command ACK)
하드웨어가 명령(서보모터 회전, 스피커 음성 재생)을 수행 완료한 후 결과를 백엔드에 회신합니다.

* **호출 시점**: 각 명령 실행 직후
* **Method**: `POST`
* **Path**: `/api/v1/devices/commands/ack`
* **Headers**: `Content-Type: application/json`
* **Request Body (JSON)**:
```json
{
  "command_id": 105,
  "device_id": "dogmate-rpi3b-01",
  "status": "completed"
}
```
* `status` 값: `"completed"` (성공) 또는 `"failed"` (실패)
* **Expected Response**:
  * Status: `200 OK`

---

### 3.4. 이상 짖음 / 배회 감지 이벤트 업로드 (Event & Snapshot Upload)
사운드 센서(A0)가 70dB 이상의 이상 소음을 감지하고 YAMNet AI 모델이 짖음으로 판단하거나, 관심구역(ROI) 장시간 배회가 감지되면 사진과 함께 긴급 보고합니다.

* **호출 시점**: 이벤트 감지 시 (단, 연속 푸시 방지 쿨다운 10초 적용)
* **Method**: `POST`
* **Path**: `/api/v1/devices/events/bark`
* **Headers**: `Content-Type: multipart/form-data`
* **Request Form Data**:
  * `device_id` (text): `"dogmate-rpi3b-01"`
  * `sound_db` (text/number): 소음 데시벨 (예: `82`)
  * `confidence` (text/number): AI 신뢰도 (예: `0.92`)
  * `image` (file/binary): 캡처된 현장 스냅샷 JPEG 바이너리 (`image/jpeg`)
* **Expected Response**:
  * Status: `200 OK` 또는 `201 Created`
  * Body (JSON):
```json
{
  "event_id": 42,
  "view_url": "https://storage.googleapis.com/bucket/events/...",
  "status": "success"
}
```

---

## 4. 백엔드 개발 시 주의사항 (Key Notes for Backend AI)

1. **디바이스 온라인 판별 로직**:
   * 하드웨어 클라이언트는 30초마다 텔레메트리를 전송하고 3초마다 명령 큐를 조회합니다.
   * 백엔드 대시보드 API에서 해당 디바이스의 최근 텔레메트리/폴링 시간과 현재 시간의 차이가 **60초~90초 이내**이면 `online: true`, 그 이상이면 `online: false`로 판별하는 것이 권장됩니다.
2. **명령 대기열 멱등성 (Idempotency)**:
   * 하드웨어가 명령을 가져가고(`GET /pending`), 성공 시 즉시 `POST /ack`를 보내므로 `status`를 `pending` ➔ `in_progress` ➔ `completed`로 상태 전이 처리해야 중복 실행을 방지할 수 있습니다.
3. **CORS 및 허용 헤더**:
   * 하드웨어 클라이언트는 파이썬 `requests` 라이브러리로 접근하므로 브라우저 CORS 제약은 없으나, 향후 웹/앱 클라이언트와의 일관성을 위해 JSON 헤더 및 Multipart 폼 데이터 처리가 정상 활성화되어 있어야 합니다.

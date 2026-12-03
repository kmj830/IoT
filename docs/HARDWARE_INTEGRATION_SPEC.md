# 🐶 DogMate 하드웨어-백엔드 연동 명세서 (Hardware-to-Backend Integration Spec)

> **대상**: 하드웨어 / 백엔드 / 프론트엔드 개발자 및 과제 심사 자료  
> **목적**: 라즈베리파이 3B+ 엣지 클라이언트([`hardware/client.py`](../hardware/client.py))와 백엔드 API 서버([`web/app.py`](../web/app.py)) 간의 핀 배치, 보정값, 통신 주기 및 REST API 계약 명세  
> **최종 갱신**: 2026-12-03 (실제 라즈베리파이 가동 코드 기준 동기화)

---

## 1. 하드웨어 디바이스 개요 (Device Overview)

* **디바이스 ID (`device_id`)**: `dogmate-rpi3b-01` (기본값, `.env`로 변경 가능)
* **하드웨어 사양**: Raspberry Pi 3 Model B V1.2 + GrovePi+ 쉴드 + 5T 폼보드 타워형 외함(`170×200×300 mm`)
* **네트워크 연동 방식**:
  * 라즈베리파이가 백엔드 서버(ngrok HTTPS 터널)로 **Outbound HTTP REST / Polling** 방식으로 통신합니다. (공유기 포트포워딩 및 고정 공인 IP 불필요)
* **실행 방식**: 라즈베리파이 `systemd` 데몬(`dogmate.service`, `pigpiod.service`)으로 부팅 시 자동 가동
* **타임아웃 설정**: 외부 네트워크 지연을 고려하여 텔레메트리·이벤트 업로드는 **12초**, 명령 폴링·ACK는 **5초** 타임아웃 적용

---

## 2. 하드웨어 핀 및 센서/액추에이터 사양 (실제 코드 기준)

기준 파일: [`hardware/config.py`](../hardware/config.py)

| 포트 / 핀 | 센서 / 부품명 | 데이터 타입 / 보정 범위 | 역할 및 동작 설명 |
| :---: | :--- | :--- | :--- |
| **`A0`** | Grove 사운드 센서 | `sound_db`: 정수 (`35~95 dB`) | 0.5초마다 5회 피크 샘플링. **`65 dB` 이상** 시 1단계 소음 트리거 → USB 마이크 1초 녹음 & YAMNet 2차 판정 |
| **`A1`** | Grove 조도 센서 | `light_level`: 정수 (`0~1023 Lux`) | 3회 중앙값 필터. **`150 Lux` 미만** 시 D7 야간 LED 자동 ON, **`180 Lux` 초과** 시 자동 OFF (히스테리시스) |
| **`D3`** | Grove 온습도 센서 (DHT11) | `temperature`: 실수(`℃`)<br>`humidity`: 실수(`%`) | 실내 온습도 측정 (`0<T<80℃`, `0<H≤100%` 유효 필터, 2초 쿨다운, 일시 NaN 시 직전 실측값 유지) |
| **`D4`** | Grove 초음파 거리 센서 | `treat_percent`: 정수 (`0~100%`) | 3회 중앙값 필터 (`1~299 cm` 유효). 외함 실측 보정 **`8.0 cm`(0%) ~ `3.0 cm`(100%)** (1cm당 20%) |
| **`D7`** | Grove LED 모듈 | 디지털 출력 (`0` / `1`) | 이상행동 감지 시 상태 표시 점등 + 야간 조도(`150/180 Lux`) 자동 안심 조명 |
| **`BCM GPIO 23`**<br>*(물리 16번 핀)* | SG-90 서보모터 | `pigpio` 하드웨어 DMA PWM<br>(`500µs`↔`2400µs`) | 원격 명령 `FEED_TREAT` 수신 시 `0° → 180°`(**2.0초 유지**) `→ 0°` 회전 원판 배출 후 PWM 해제 |
| **`USB`** | USB 웹캠 (마이크 내장) | `640×480` JPEG / `16kHz` Mono PCM | 짖음 1단계 트리거 시 0.975초 오디오 녹음(YAMNet) 및 현장 캡처 → SSD MobileNet 현관문 ROI 판별 |
| **`3.5mm AUX`** | 패시브 스피커 | WAV / 사인파 알림음 (`aplay`) | 원격 명령 `PLAY_VOICE` 수신 시 보호자 음성 다운로드·`ffmpeg` 변환 후 재생 + 부저 대체 알림음 출력 |
| *(미사용)* | ~~`D6` Grove 부저~~ | - | 3.5mm 스피커 사인파 알림음([`alerts.py`](../hardware/actuators/alerts.py))으로 대체 |

> **I2C 안정성**: 모든 GrovePi+ 센서·LED 접근은 [`hardware/sensors/grove_lock.py`](../hardware/sensors/grove_lock.py)의 `threading.Lock`으로 직렬화되어 멀티스레드 I2C 충돌을 방지합니다.

---

## 3. 상태별 제어 및 AI 판정 임계값

| 조건 | 동작 / 출력 | 관련 기능 |
| :--- | :--- | :---: |
| 사운드 `< 65 dB` | 대기 (AI 미호출, 저부하 유지) | F1 |
| 사운드 `≥ 65 dB` + YAMNet `< 0.35` | 일반 생활 소음으로 필터링 (알림 생략) | F1 |
| 사운드 `≥ 65 dB` + YAMNet `≥ 0.35` | 짖음 확정 → 사진 캡처 + Vision AI 판별 + 서버 업로드 + FCM 푸시 + LED + 알림음 (`5초` 쿨다운) | F1 |
| 짖음 시점 캡처 내 강아지 `≥ 0.40` & `DOORWAY_ROI_BOX` 내부 | 파일명 `door_pacing_bark.jpg` 업로드 → **`doorway`(현관문 짖음)** 분류 | 추가 기능 |
| 조도 `< 150 Lux` / `> 180 Lux` | 야간 안심 LED(`D7`) 자동 ON / OFF | F5 |
| `FEED_TREAT` 명령 수신 | 서보모터 `0°→180°(2.0초)→0°` + 알림음 + 즉시 텔레메트리 갱신 + ACK 회신 | F3 · F4 |
| `PLAY_VOICE` 명령 수신 | 보호자 음성 다운로드 → `ffmpeg` 16kHz PCM 변환 → 3.5mm 스피커 재생 + ACK 회신 | F2 |

---

## 4. 백엔드 연동 API 규격 (API Endpoints & Contracts)

하드웨어 클라이언트(`hardware/client.py`)는 아래 **4개 REST 엔드포인트**를 호출합니다. (ngrok 경고 우회 헤더 `ngrok-skip-browser-warning: true` 자동 포함)

### 4.1. 텔레메트리 주기 전송 (Telemetry Push)
* **호출 주기**: **3초** (`TELEMETRY_INTERVAL_SEC = 3`, 발표·시연용 실시간 갱신) + 간식 급여 직후 즉시 1회 추가 호출
* **Endpoint**: `POST /api/v1/devices/telemetry`
* **Request Body (JSON)**:
```json
{
  "device_id": "dogmate-rpi3b-01",
  "temperature": 24.0,
  "humidity": 42.0,
  "light_level": 320,
  "treat_percent": 60
}
```
* **Expected Response**: `201 Created` (`{"status": "success", "telemetry_id": ...}`)

### 4.2. 원격 명령 대기열 폴링 (Command Polling)
* **호출 주기**: **2초** (`COMMAND_POLL_INTERVAL_SEC = 2`)
* **Endpoint**: `GET /api/v1/devices/commands/pending?device_id=dogmate-rpi3b-01`
* **Expected Response**: `200 OK` — 대기 중인 명령 배열 (`pending` → `sent` 상태 전이)
```json
[
  {
    "id": 105,
    "command_type": "FEED_TREAT",
    "payload": { "amount": 1 },
    "created_at": "2026-12-03T02:27:49+00:00"
  },
  {
    "id": 106,
    "command_type": "PLAY_VOICE",
    "payload": { "voice_url": "https://<host>/api/v1/app/photos/voices/dogmate-rpi3b-01/sample.wav" },
    "created_at": "2026-12-03T02:28:10+00:00"
  }
]
```

### 4.3. 명령 실행 완료 보고 (Command ACK)
* **호출 시점**: 각 명령 실행 직후
* **Endpoint**: `POST /api/v1/devices/commands/ack`
* **Request Body (JSON)**:
```json
{
  "command_id": 105,
  "device_id": "dogmate-rpi3b-01",
  "status": "completed"
}
```
* `status`: `"completed"` 또는 `"failed"` → `200 OK`

### 4.4. 이상 짖음 / 현관문 배회 이벤트 업로드 (Event & Snapshot Upload)
* **호출 시점**: YAMNet 짖음 확정 또는 현관문 배회 감지 시 (쿨다운 **5초**)
* **Endpoint**: `POST /api/v1/devices/events/bark` (`multipart/form-data`)
* **Request Form Data**:
  * `device_id`: `"dogmate-rpi3b-01"`
  * `sound_db`: 소음 데시벨 (예: `82`)
  * `confidence`: AI 신뢰도 (예: `0.89`)
  * `image`: 캡처된 현장 스냅샷 JPEG 바이너리 (현관문 ROI 감지 시 파일명에 `door`/`pacing` 포함)
* **Expected Response**: `201 Created`
```json
{
  "status": "success",
  "event_id": 92,
  "alert_processed": true,
  "gcs_blob": "events/dogmate-rpi3b-01/2b7aef87d5a740d68b8a7c28fec5c083.jpg",
  "view_url": "https://<host>/api/v1/app/photos/events/dogmate-rpi3b-01/2b7aef87d5a740d68b8a7c28fec5c083.jpg"
}
```

---

## 5. 연동 시 주의사항

1. **디바이스 온라인 판별**: 최근 **90초 이내** 하트비트/폴링/텔레메트리 수신 여부로 `online: true/false`를 동적 판별합니다.
2. **명령 멱등성**: `GET /commands/pending` 조회 시 즉시 `pending → sent`로 전이하고, 실행 완료 시 `POST /commands/ack`로 `completed`/`failed` 처리하여 중복 투출·재생을 방지합니다.
3. **미디어 스트리밍**: 사진·음성 파일은 백엔드 로컬 스토리지(`web/static/uploads/`)에 우선 저장되며, `GET /api/v1/app/photos/<blob>` 프록시를 통해 iOS 앱과 라즈베리파이에 안전하게 서빙됩니다.

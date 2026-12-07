# 🐶 멍메이트 (DogMate)

### 반려동물 분리불안 & 이상행동 원격 케어 IoT 시스템

> **국립금오공과대학교 컴퓨터공학전공** · 2026학년도 2학기 **IoT기초설계** (담당: 손기봉 교수님)  
> Edge AI(YAMNet · SSD MobileNet) 기반 2단계 이상행동 감지, 타워형 간식 급식 외함, iOS 보호자 앱을 결합한 월 0원 원격 펫케어 솔루션

![Python](https://img.shields.io/badge/Python-3.11+-3776AB?style=flat-square&logo=python&logoColor=white)
![Flask](https://img.shields.io/badge/Flask--RESTX-API%20%26%20Swagger-000000?style=flat-square&logo=flask&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-iOS%2017+-F05138?style=flat-square&logo=swift&logoColor=white)
![Raspberry Pi](https://img.shields.io/badge/Raspberry%20Pi-3B%2B%20%2F%20GrovePi%2B-A22846?style=flat-square&logo=raspberrypi&logoColor=white)
![TensorFlow Lite](https://img.shields.io/badge/Edge%20AI-TFLite%20(YAMNet%20%2F%20SSD)-FF6F00?style=flat-square&logo=tensorflow&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL%2015-3ECF8E?style=flat-square&logo=supabase&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-FCM%20Push-FFCA28?style=flat-square&logo=firebase&logoColor=black)

---

## 📌 1. 프로젝트 개요 및 기획 배경

### 해결하려는 문제
1. **분리불안 행동 발생** *(Ogata, 2016)*: 보호자 부재 시 반려견의 짖음·하울링·현관문 앞 서성임·파괴 행동이 빈번하게 발생합니다.
2. **외출 직후 골든타임 대응 부재** *(Ogata, 2016)*: 분리불안 증상은 외출 직후 짧은 시간에 집중되므로 즉각적인 감지와 진정 개입이 필요합니다.
3. **실내 환경·급여 상태 확인 불가** *(Jordan et al., 2016)*: 보호자가 외출 중에는 실내 온도·습도·밝기 및 간식 잔여량을 실시간으로 확인할 수 없습니다.

### 기존 상용 펫캠 대비 차별점 (경제성 & 기능)
| 비교 항목 | 상용 펫캠 (Furbo 360° 기준) | 🐶 **멍메이트 (DogMate)** |
| :--- | :---: | :---: |
| **초기 도입 비용** | 약 247,480원 | **14,900원** *(웹캠 1개 구매, 보유 키트 활용 — 초기 비용 약 6%)* |
| **월 구독료** | 약 13,437원 / 월 | **0원** *(무료 클라우드 티어 + 온디바이스 Edge AI)* |
| **이상행동 판별** | 유료 클라우드 AI 구독 필요 | **라즈베리파이 온디바이스 2단계 AI** (YAMNet + SSD MobileNet ROI) |
| **환경 & 재고 케어** | 미지원 | 온습도·조도·야간 자동 LED + 초음파 간식 잔여량(%) 실시간 측정 |

---

## 🎯 2. 4단계 케어 흐름 및 핵심 기능 (6 / 6 구현 완료)

```text
[01 감지 (F1 · 추가)]  ➔  [02 진정 (F2)]  ➔  [03 보상 (F3)]  ➔  [04 피드백 (F4 · F5)]
  2단계 짖음·현관문 판별     보호자 음성 송출      원격 간식 투출      잔여량·온습도·조도·LED
           ▲___________________________________________________________________|
```

| 코드 | 기능명 | 구현 내용 |
| :---: | :--- | :--- |
| **F1** | **이상 짖음 감지 & 긴급 알림** | Grove 사운드 센서(`≥65dB`) 1차 트리거 → USB 마이크 0.975초 녹음 → **YAMNet TFLite**(`≥0.35`) 2차 판별 → 현장 사진 업로드 & **FCM 푸시** |
| **추가** | **현관문 짖음(ROI) 자동 분류** | 짖음 확정 시 캡처 프레임에서 **COCO SSD MobileNet v1 TFLite**(`≥0.40`)로 강아지가 `DOORWAY_ROI_BOX` 내에 있으면 `doorway` 이벤트로 자동 분류 |
| **F2** | **보호자 Push-to-Talk 음성 송출** | iOS 앱에서 녹음한 위로 음성을 업로드 → 라즈베리파이가 다운로드·`ffmpeg` 변환 후 **3.5mm 스피커**로 즉시 재생 |
| **F3** | **원격 간식 배출** | 앱 [간식 주기] 요청 → `device_commands` 큐 폴링 → **SG-90 서보모터**(`pigpio` DMA PWM) `0°→180°(2.0초 유지)→0°` 회전 원판 배출 + ACK 완료 보고 |
| **F4** | **간식 잔여량 측정** | Grove 초음파 거리 센서(`D4`) 3회 중앙값 필터로 간식 높이 실측 → `8.0cm(0%) ~ 3.0cm(100%)` 환산 |
| **F5** | **실내 환경 모니터링 & 야간 LED** | DHT11 온습도(`D3`)·조도(`A1`) 3초 주기 실시간 전송 + 조도 `<150 Lux` 자동 점등 / `>180 Lux` 자동 소등 히스테리시스 LED(`D7`) |

---

## 🏛️ 3. 시스템 아키텍처

```mermaid
flowchart LR
    subgraph EDGE["Edge Device (Raspberry Pi 3B+ · GrovePi+ · 5T Tower Enclosure)"]
        S["Sensors<br/>Sound A0 · Light A1<br/>DHT11 D3 · Ultrasonic D4"]
        AI["On-Demand Edge AI<br/>YAMNet TFLite (Audio)<br/>SSD MobileNet TFLite (ROI)"]
        ACT["Actuators<br/>SG-90 Servo (BCM 23)<br/>3.5mm Speaker · LED D7"]
        DAEMON["hardware/client.py<br/>(systemd: dogmate)"]
        S --> DAEMON
        DAEMON --> AI
        DAEMON --> ACT
    end

    subgraph BACKEND["Backend & Cloud ($0 Free-Tier)"]
        API["Flask-RESTX API Server<br/>(Port 5001 · Swagger /docs)<br/>+ ngrok HTTPS Tunnel"]
        MEDIA["Local Media Storage<br/>(web/static/uploads)<br/>/api/v1/app/photos Proxy"]
        DB[("Supabase<br/>PostgreSQL 15")]
        FCM["Firebase Cloud<br/>Messaging (FCM)"]
        API <--> DB
        API <--> MEDIA
        API --> FCM
    end

    subgraph CLIENT["Guardian Client"]
        IOS["iOS App (SwiftUI, iOS 17+)<br/>Home · Push-to-Talk<br/>Anxiety Feed · Trend Chart"]
        WEB["Web Dashboard<br/>(GET /)"]
    end

    DAEMON -- "Telemetry (3s) / Bark+Photo<br/>Command Poll (2s) / ACK" --> API
    IOS <-- "REST API (2s Polling)" --> API
    WEB <-- "REST API (10s)" --> API
    FCM -- "Urgent Bark / Doorway Push" --> IOS
```

### 🧠 엣지 리소스 최적화 전략 (RPi 3B 1GB RAM 맞춤형)
- **상시 저부하 감시**: 평상시에는 경량 아날로그 사운드 센서(`A0`, 0.5초 주기)와 환경 센서(3초 주기)만 최소 CPU로 동작합니다.
- **2단계 온디맨드 AI 추론**: `65 dB` 이상 소음 급증 시에만 USB 마이크 0.975초 녹음 → **YAMNet** 추론 → 짖음 확정(`≥0.35`) 시에만 웹캠 1프레임 캡처 및 **SSD MobileNet** 현관문 ROI 추론을 수행하여 발열·메모리 고갈을 원천 차단합니다.
- **멀티스레드 I2C 보호**: 모든 GrovePi+ 센서·LED 접근을 [`GROVE_LOCK`](./hardware/sensors/grove_lock.py)으로 직렬화하여 버스 충돌을 방지합니다.

---

## 🔌 4. 하드웨어 핀맵 및 임계값 명세

실제 가동 코드([`hardware/config.py`](./hardware/config.py)) 기준 최종 배선 및 보정값입니다.

### ① 하드웨어 핀 배치
| 포트 / 핀 | 부품명 | 용도 및 동작 |
| :---: | :--- | :--- |
| **`A0`** | Grove 사운드 센서 | 1단계 소음 피크 측정 (`35~95 dB`), `65 dB` 이상 시 YAMNet 트리거 |
| **`A1`** | Grove 조도 센서 | 실내 밝기 측정 (`0~1023 Lux`), 3회 중앙값 필터, 야간 LED 연동 |
| **`D3`** | Grove 온습도 센서 (DHT11) | 실내 온도(℃) · 습도(%) 측정 (2초 쿨다운, NaN 시 직전 실측값 유지) |
| **`D4`** | Grove 초음파 거리 센서 | 간식통 잔여량 측정 (`1~299 cm` 유효 필터, 3회 중앙값) |
| **`D7`** | Grove LED 모듈 | 이상행동 상태 표시등 & 야간 안심 조명 |
| **`BCM GPIO 23`** *(물리 16번)* | SG-90 서보모터 | `pigpio` 하드웨어 DMA PWM (`500µs`↔`2400µs`), 회전 원판 배출 |
| **`USB`** | USB 웹캠 (마이크 내장) | 현장 사진 캡처(`640×480` JPEG) & YAMNet 16kHz Mono 녹음 |
| **`3.5mm AUX`** | 패시브 스피커 | 보호자 위로 음성(`PLAY_VOICE`) 및 부저 대체 알림음 출력 |

### ② 주요 임계값 & 통신 주기
| 항목 | 설정값 | 비고 |
| :--- | :---: | :--- |
| **간식통 초음파 보정 (`D4`)** | **`8.0 cm` (0%) ~ `3.0 cm` (100%)** | 실제 외함 빈 통 실측 기준 (1cm당 20%) |
| **서보모터 열림 시간** | **`2.0 초`** (`180°` 유지) | `0°→180°(2.0초)→0°` 후 PWM 신호 해제 |
| **1단계 소음 / 2단계 YAMNet** | **`≥ 65 dB`** / **`≥ 0.35`** | 짖음 이벤트 쿨다운 **`5 초`** |
| **현관문 ROI 강아지 탐지** | **`≥ 0.40`** | `DOORWAY_ROI_BOX = (0.10, 0.20, 0.85, 0.98)` |
| **야간 안심 LED 히스테리시스** | **`< 150 Lux` ON / `> 180 Lux` OFF** | 경계값 깜빡임 방지 (`30 Lux` 마진) |
| **통신 주기** | 텔레메트리 **`3 초`** · 명령 폴링 **`2 초`** | iOS 앱 폴링 **`2 초`** · 온라인 판정 **`90 초`** 이내 |

---

## 🏗️ 5. 타워형 외함 제작 (5T 폼보드)

- **규격**: 폭 `170` × 깊이 `200` × 높이 `300 mm`, 총 **22장** 판 구성, **A3 1:1 인쇄 도면 v7 (9장)**
- **조립 방식**: **Tab & Slot 무접착 핑거 조인트** + 판 겹치기 부품 맞춤 홈
- **간섭 차단 설계**: DHT11 외부 통풍 분리 칸(Pi 발열 차단), LED↔조도 센서 이면 분리(광 간섭 차단), 사운드 센서↔서보·스피커 반대편 배치(소음 간섭 차단)
- **3D 모델 검증**: 도면 v1 → v8.1 반복 개선으로 판 겹침 **7곳 → 0곳** 해소
- 상세 규격 및 도면 규칙: [`docs/ENCLOSURE_DESIGN.md`](./docs/ENCLOSURE_DESIGN.md) · [3D 단면/배출 모델 보기](https://claude.ai/artifact/Dtf77ZoxP2TAipSK2sKQM8)

---

## 🛠️ 6. 기술 스택 및 프로젝트 구조

| 영역 | 사용 기술 |
| :--- | :--- |
| **Edge / Hardware** | Raspberry Pi 3B+, GrovePi+, Python 3, `grovepi`, `pigpio`, `tflite-runtime`, OpenCV, Pillow, `ffmpeg`, `aplay`, `arecord` |
| **Edge AI Models** | Google YAMNet (`yamnet.tflite`, 3.9MB), COCO SSD MobileNet v1 (`ssd_mobilenet_v1.tflite`, 4.0MB) |
| **Backend / Cloud** | Python Flask, Flask-RESTX (Swagger UI), Flask-CORS, Supabase (PostgreSQL 15), `psycopg2`, Firebase Admin SDK (FCM), ngrok |
| **Mobile / Web Client** | SwiftUI (iOS 17+, Swift Charts, AVFoundation), HTML5 / CSS3 / Vanilla JS 대시보드 |
| **CI / QA** | GitHub Actions (`flake8` + Flask import check), 19개 항목 E2E 자동 검증 스크립트 |

```text
IoT/
├── hardware/                       # 라즈베리파이 엣지 클라이언트 및 하드웨어 제어
│   ├── client.py                   # 멀티스레드 통합 엣지 데몬 (텔레메트리/폴링/소음감시)
│   ├── config.py                   # 핀맵, 센서 보정값, AI 임계값, 통신 주기 설정
│   ├── camera.py                   # USB 웹캠 / PiCamera 스냅샷 캡처
│   ├── simulate.py                 # 하드웨어 미연결 환경 대화형 시뮬레이터
│   ├── sensors/                    # environment.py(온습도/조도/초음파), sound.py, grove_lock.py
│   ├── actuators/                  # servo.py(pigpio), speaker.py(ffmpeg/aplay), alerts.py(LED/알림음)
│   ├── ai/                         # yamnet_detector.py, roi_motion_detector.py(SSD MobileNet)
│   └── models/                     # yamnet.tflite, ssd_mobilenet_v1.tflite, 클래스 맵
├── web/                            # Flask RESTX 백엔드 및 웹 대시보드
│   ├── app.py                      # REST API, Swagger UI(/docs), 보안 사진 프록시(/photos)
│   ├── db.py                       # Supabase PostgreSQL 15 컨텍스트 매니저
│   ├── storage.py                  # 로컬 우선 미디어 스토리지 (USE_GCS=true 시 GCS 연동)
│   ├── fcm.py                      # Firebase FCM 긴급 푸시 발송 (BARK / DOORWAY)
│   └── templates/index.html        # 실시간 웹 모니터링 대시보드
├── frontend/                       # 보호자용 iOS 네이티브 앱 (SwiftUI, iOS 17+)
│   ├── DogMate.xcodeproj/          # Xcode 프로젝트
│   ├── project.yml                 # XcodeGen 설정
│   └── DogMate/                    # Views(Home/Feed/Interaction/Trend), ViewModels, Core(Network/Audio)
├── scripts/                        # 전체 시스템 E2E 테스트 & PDF 검증 보고서 생성 스크립트
├── docs/                           # 설계서, 외함 도면 명세, API 스펙, 검증 보고서, 최종 발표 PPT
│   ├── presentation/               # 멍메이트_최종발표_v4.pptx (최종본), v3/v2/v1.pptx
│   ├── ENCLOSURE_DESIGN.md         # 타워형 외함 제작 명세서
│   ├── HARDWARE_INTEGRATION_SPEC.md
│   ├── BACKEND_SPEC.md
│   ├── TEST_REPORT.md
│   └── for_frontend/               # 프론트엔드 연동 API/요구사항 명세
├── .env.example                    # 환경변수 템플릿
├── requirements.txt
└── Dockerfile
```

---

## 📡 7. 핵심 REST API 요약

서버 실행 후 **`http://127.0.0.1:5001/docs`** 에서 Swagger UI로 전체 API를 테스트할 수 있습니다.

| 구분 | Method | Endpoint | 설명 |
| :---: | :---: | :--- | :--- |
| **Health** | `GET` | `/api/v1/health` | DB(Supabase) 및 스토리지 상태 점검 |
| **Device** | `POST` | `/api/v1/devices/telemetry` | 환경 센서 텔레메트리 적재 및 하트비트 갱신 |
| **Device** | `POST` | `/api/v1/devices/events/bark` | 짖음/현관문 이벤트 사진 업로드 및 FCM 푸시 트리거 |
| **Device** | `GET` | `/api/v1/devices/commands/pending` | 미실행 원격 명령 조회 (`pending → sent`) |
| **Device** | `POST` | `/api/v1/devices/commands/ack` | 서보/스피커 실행 결과 보고 (`completed`/`failed`) |
| **App** | `GET` | `/api/v1/app/status` | 디바이스 온라인 여부(90초 기준) · 최신 센서 · 최근 이벤트 |
| **App** | `GET` | `/api/v1/app/events` | 최근 이상행동(짖음/`doorway`) 내역 및 캡처 사진 목록 |
| **App** | `GET` | `/api/v1/app/telemetry/history` | 차트용 시계열 센서 히스토리 (`NaN` 자동 필터링) |
| **App** | `POST` | `/api/v1/app/feed` | 원격 간식 투출 명령 등록 (`FEED_TREAT`) |
| **App** | `POST` | `/api/v1/app/voice` | 보호자 위로 음성 업로드 및 스피커 재생 명령 (`PLAY_VOICE`) |
| **Media** | `GET` | `/api/v1/app/photos/<blob_name>` | 캡처 사진 및 음성 파일 보안 스트리밍 프록시 |

---

## 🚀 8. 설치 및 실행 가이드 (Quick Start)

### ① 환경 설정 및 의존성 설치
```bash
# 1. 가상환경 생성 및 활성화
python3 -m venv .venv
source .venv/bin/activate

# 2. 패키지 설치
pip install -r requirements.txt

# 3. 환경변수 설정 (.env.example 참고)
cp .env.example .env
# .env 파일에 DATABASE_URL, API_BASE_URL, PORT=5001 설정
# Firebase FCM 사용 시 secrets/firebase-key.json 배치
```

### ② 백엔드 API 서버 & ngrok 터널링 실행
```bash
# 터미널 1: Flask API 서버 (포트 5001)
.venv/bin/python3 web/app.py

# 터미널 2: 외부 HTTPS 터널링 (라즈베리파이 & iOS 앱 연동용)
ngrok http 5001
```
- 웹 대시보드: `http://127.0.0.1:5001`
- Swagger API 문서: `http://127.0.0.1:5001/docs`

### ③ 라즈베리파이 엣지 클라이언트 실행
```bash
# 라즈베리파이 실기기 (pigpiod 활성화 필요)
sudo systemctl enable --now pigpiod
python3 hardware/client.py --cloud

# (선택) 하드웨어 없이 맥북/PC에서 동작 시뮬레이션
.venv/bin/python3 hardware/simulate.py
```

### ④ iOS 보호자 앱 실행
1. Xcode에서 [`frontend/DogMate.xcodeproj`](./frontend/DogMate.xcodeproj) 열기 (iOS 17.0+)
2. [`APIClient.swift`](./frontend/DogMate/Core/Network/APIClient.swift)의 서버 URL 확인 후 시뮬레이터 또는 실기기 빌드/실행

---

## ✅ 9. 시스템 검증 결과

- **E2E 종합 검증**: [`scripts/run_full_system_test.py`](./scripts/run_full_system_test.py) 기준 **19 / 19 항목 PASS (성공률 100%)** — 상세 결과는 [`docs/TEST_REPORT.md`](./docs/TEST_REPORT.md) 및 [`docs/시스템_구현_및_배포_검증_보고서.pdf`](./docs/시스템_구현_및_배포_검증_보고서.pdf) 참조
- **CI 자동 검증**: GitHub Actions([`.github/workflows/ci.yml`](./.github/workflows/ci.yml))에서 Push/PR마다 `flake8` 구문 검사 및 `web.app` 모듈 임포트 자동 검증

---

## 👥 10. 팀원 및 역할 분담

| 이름 | 담당 업무 |
| :--- | :--- |
| **김민중** | 프론트엔드 (iOS SwiftUI 앱), 백엔드 (Flask RESTX · Supabase · FCM), Edge AI (YAMNet · SSD MobileNet ROI) |
| **김영재** | 하드웨어 (GrovePi+ 센서·액추에이터 통합), 타워형 외함 설계·제작 (도면 v7 · 3D 검증), 발표 자료(PPT), 발표 |

---

## 📚 11. 참고문헌

1. Maros, K., Pongrácz, P., Bárdos, G., Molnár, C., Faragó, T., & Miklósi, Á. (2008). *Dogs can discriminate barks from different situations.* Applied Animal Behaviour Science, 114(1-2), 159–167.
2. Shin, Y.-J., & Shin, N.-S. (2016). *Evaluation of effects of olfactory and auditory stimulation on separation anxiety by salivary cortisol measurement in dogs.* Journal of Veterinary Science, 17(2), 153–158.
3. Ogata, N. (2016). *Separation anxiety in dogs: What progress has been made in our understanding of the most common behavioral problems in dogs?* Journal of Veterinary Behavior, 16, 28–35.
4. Jordan, M., Bauer, A. E., Stella, J. L., & Croney, C. (2016). *Temperature Requirements for Dogs (VA-16-W).* Purdue University Center for Animal Welfare Science.

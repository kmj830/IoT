import os
from dotenv import load_dotenv

load_dotenv()

# ==========================================
# 🐶 멍메이트(DogMate) 엣지 하드웨어 설정
# ==========================================

# 1. 백엔드 연동 설정 (로컬 서버 + ngrok 터널링)
NGROK_URL = "https://acetone-suffocate-uncombed.ngrok-free.dev"
CLOUD_RUN_URL = NGROK_URL  # 하위 호환성 유지
API_BASE_URL = os.getenv("API_BASE_URL", NGROK_URL)
DEVICE_ID = os.getenv("DEVICE_ID", "dogmate-rpi3b-01")

# 2. 통신 주기 설정
TELEMETRY_INTERVAL_SEC = int(os.getenv("TELEMETRY_INTERVAL_SEC", "3"))    # 센서 주기 보고 (발표·시연용 3초)
COMMAND_POLL_INTERVAL_SEC = int(os.getenv("COMMAND_POLL_INTERVAL_SEC", "2"))  # 원격 명령 폴링 (2초)

# 3. GrovePi+ 핀 번호 매핑
PIN_SOUND_SENSOR = 0       # A0: 사운드 센서 (아날로그 소음 감지)
PIN_LIGHT_SENSOR = 1       # A1: 조도 센서 (아날로그 밝기 감지)
PIN_DHT_SENSOR = 3         # D3: 온습도 센서 (DHT11/DHT22 디지털)
PIN_ULTRASONIC_SENSOR = 4  # D4: 초음파 거리 센서 (디지털 거리 측정)
PIN_SERVO_MOTOR = 23       # BCM GPIO 23 (물리 16번 핀, 26핀 헤더 바깥줄 8번째): SG-90 간식 투출 서보모터
PIN_BUZZER = 6             # D6: 부저 (미사용, 스피커 대체)
PIN_LED = 7                # D7: 상태 표시 LED

# 4. 간식통(초음파) 보정 설정 (단위: cm)
# 현재 빈 간식통 실측 기준(8cm = 0%):
# 8cm 이상 멀어지면 0% (비었음), 3cm 이하로 가까워지면 100% (가득 참)
TREAT_CONTAINER_EMPTY_CM = float(os.getenv("TREAT_CONTAINER_EMPTY_CM", "8.0"))
TREAT_CONTAINER_FULL_CM = float(os.getenv("TREAT_CONTAINER_FULL_CM", "3.0"))

# 5. 이상 짖음 감지 임계값
SOUND_ALERT_THRESHOLD = 65       # Grove 사운드센서 65dB 이상 시 AI 추론 트리거 (실측 배경소음 58~59dB 대비 균형값)
BARK_CONFIDENCE_THRESHOLD = 0.35 # YAMNet 짖음 신뢰도 임계값 (기획서 기준 유지)
BARK_COOLDOWN_SEC = 5            # 연속 짖음 이벤트 업로드 쿨다운 (발표·시연용 5초)

# 6. 야간 안심 조명 (조도 센서 연동)
NIGHT_LIGHT_THRESHOLD_LUX = 150  # 150 Lux 이하 시 야간 안심 LED 자동 점등

# 7. 현관문 배회(ROI) 및 강아지 객체 인식 임계값 (Ogata 2016 논문 기반)
DOORWAY_STAY_THRESHOLD_SEC = 5.0 # 현관 구역 5초 이상 지속 체류 시 분리불안 배회 경보 트리거
DOORWAY_ROI_BOX = (0.10, 0.20, 0.85, 0.98)  # (xmin, ymin, xmax, ymax) 정규화 현관문 ROI 좌표
DOG_DETECTION_THRESHOLD = 0.40   # COCO SSD MobileNet 강아지(dog) 탐지 신뢰도 임계값


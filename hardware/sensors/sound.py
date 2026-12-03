import random
import time

try:
    import grovepi
    GROVE_AVAILABLE = True
except (ImportError, RuntimeError):
    grovepi = None
    GROVE_AVAILABLE = False

from hardware.config import PIN_SOUND_SENSOR, SOUND_ALERT_THRESHOLD
from hardware.sensors.grove_lock import GROVE_LOCK

_last_valid_db = 35


def read_sound_level():
    """
    Grove 사운드 센서(A0) 아날로그 값을 읽어와 실시간 데시벨(dB) 근사치(35~95dB)로 환산합니다.
    짧은 피크 샘플링(5회)을 통해 순간적인 짖음/박수 소음을 놓치지 않도록 합니다.
    """
    global _last_valid_db
    if GROVE_AVAILABLE:
        try:
            peak_val = -1
            for _ in range(5):
                with GROVE_LOCK:
                    val = grovepi.analogRead(PIN_SOUND_SENSOR)
                if val is not None and 0 <= val <= 1023 and val > peak_val:
                    peak_val = int(val)
                time.sleep(0.01)

            if peak_val >= 0:
                # 캘리브레이션: 평상시 0~25 (35~42dB 조용한 실내), 소음/짖음 시 200~800 (65~95dB)
                if peak_val <= 25:
                    _last_valid_db = 35 + int(peak_val * 0.3)
                else:
                    _last_valid_db = min(95, 42 + int((peak_val / 700.0) * 50))
                return _last_valid_db
        except Exception as e:
            print(f"[Sensor Error] 사운드 센서 읽기 실패: {e}")
        return _last_valid_db

    # 가상 시뮬레이션: 평상시 42~54dB (Mac 개발 환경 전용)
    return random.randint(42, 54)


def detect_noise_spike(threshold_db=SOUND_ALERT_THRESHOLD):
    """
    설정된 데시벨 임계값(기본 70dB)을 초과하는 소음 급증이 감지되었는지 확인합니다.
    """
    current_db = read_sound_level()
    return current_db >= threshold_db, current_db


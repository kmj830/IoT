import time
from datetime import datetime

try:
    import pigpio
    PIGPIO_AVAILABLE = True
except ImportError:
    pigpio = None
    PIGPIO_AVAILABLE = False

try:
    import RPi.GPIO as GPIO
    GPIO_AVAILABLE = True
except (ImportError, RuntimeError):
    GPIO = None
    GPIO_AVAILABLE = False

from hardware.config import PIN_SERVO_MOTOR
from hardware.sensors.environment import consume_treat_in_simulation

# 라즈베리파이 BCM 핀 번호 (hardware/config.py의 PIN_SERVO_MOTOR 사용)
SERVO_GPIO_PIN = PIN_SERVO_MOTOR


def _now():
    return datetime.now().strftime("%H:%M:%S")


def dispense_treat(amount=1):
    """
    SG-90 서보모터를 180도 회전시켜 간식을 배출하고 원위치(0도)로 복귀시킵니다.
    """
    print(f"\n[{_now()}] 🍖 [Servo BCM {SERVO_GPIO_PIN}] 원격 간식 투출 시작 (요청 수량: {amount}회)", flush=True)

    # 1순위: pigpio 하드웨어 DMA PWM (지터 없는 정밀 제어)
    if PIGPIO_AVAILABLE and pigpio is not None:
        pi = None
        try:
            pi = pigpio.pi()
            if pi.connected:
                print(f"[{_now()}] 🔒 [Servo 상태] 닫힘 (초기 위치 0°, pulse=500µs)", flush=True)
                pi.set_servo_pulsewidth(SERVO_GPIO_PIN, 500)  # 0도
                time.sleep(0.3)
                for idx in range(amount):
                    print(f"[{_now()}] 🔓 [Servo 상태] 열림! (180° 배출구 개방, pulse=2400µs, 2.0초 유지) [{idx+1}/{amount}]", flush=True)
                    pi.set_servo_pulsewidth(SERVO_GPIO_PIN, 2400)  # 180도 열림
                    time.sleep(2.0)
                    print(f"[{_now()}] 🔒 [Servo 상태] 닫힘! (0° 원위치 복귀, pulse=500µs) [{idx+1}/{amount}]", flush=True)
                    pi.set_servo_pulsewidth(SERVO_GPIO_PIN, 500)   # 0도 닫힘
                    time.sleep(0.5)
                pi.set_servo_pulsewidth(SERVO_GPIO_PIN, 0)  # PWM 신호 해제 (발열/떨림 방지)
                pi.stop()
                print(f"[{_now()}] ✅ [Servo 상태] 간식 투출 완료 (pigpio BCM {SERVO_GPIO_PIN})", flush=True)
                return True
            pi.stop()
        except Exception as e:
            print(f"[{_now()}] ⚠️ [Actuator Warning] pigpio 제어 실패, RPi.GPIO 폴백 시도: {e}", flush=True)
            if pi is not None:
                try:
                    pi.stop()
                except Exception:
                    pass

    # 2순위: RPi.GPIO 소프트웨어 PWM
    if GPIO_AVAILABLE and GPIO is not None:
        pwm = None
        try:
            GPIO.setwarnings(False)
            GPIO.setmode(GPIO.BCM)
            GPIO.setup(SERVO_GPIO_PIN, GPIO.OUT)
            pwm = GPIO.PWM(SERVO_GPIO_PIN, 50)  # 50Hz (20ms 주기)
            print(f"[{_now()}] 🔒 [Servo 상태] 닫힘 (초기 위치 0°, duty=2.5%)", flush=True)
            pwm.start(2.5)  # 0도 (닫힘 상태)
            time.sleep(0.3)

            for idx in range(amount):
                print(f"[{_now()}] 🔓 [Servo 상태] 열림! (180° 배출구 개방, duty=12.5%, 2.0초 유지) [{idx+1}/{amount}]", flush=True)
                pwm.ChangeDutyCycle(12.5)
                time.sleep(2.0)
                print(f"[{_now()}] 🔒 [Servo 상태] 닫힘! (0° 원위치 복귀, duty=2.5%) [{idx+1}/{amount}]", flush=True)
                pwm.ChangeDutyCycle(2.5)
                time.sleep(0.5)

            pwm.stop()
            GPIO.cleanup(SERVO_GPIO_PIN)
            print(f"[{_now()}] ✅ [Servo 상태] 간식 투출 완료 (RPi.GPIO BCM {SERVO_GPIO_PIN})", flush=True)
            return True
        except Exception as e:
            print(f"[{_now()}] ❌ [Actuator Error] 서보모터 구동 실패: {e}", flush=True)
            if pwm is not None:
                try:
                    pwm.stop()
                except Exception:
                    pass
            return False

    # 가상 시뮬레이션 모드 (맥북 / 개발 환경)
    print(f"[{_now()}] 🔓 [Servo SIM] 열림! (180° 회전, 2.0초 유지)", flush=True)
    time.sleep(2.0)
    consume_treat_in_simulation(amount * 5)
    time.sleep(0.5)
    print(f"[{_now()}] 🔒 [Servo SIM] 닫힘! (0° 복귀 완료)", flush=True)
    return True

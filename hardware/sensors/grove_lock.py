import threading

# GrovePi+ 보드는 단일 I2C 버스로 통신하므로 멀티스레드 동시 접근 충돌을 막기 위해 전역 락을 사용합니다.
GROVE_LOCK = threading.RLock()

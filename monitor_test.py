#!/usr/bin/env python3
"""
DogMate 실시간 전체 이벤트 모니터 (맥북 터미널용)
- 웹/앱 요청: 간식 투출(feed), 음성 전송(voice -> testsound), 짖음 업로드(bark), 에러
- 라즈베리파이: 모든 명령 수신, 서보모터 열림/닫힘, 스피커 재생/알림음, 소음/YAMNet/LED/센서 텔레메트리

실행: python3 monitor_test.py
"""
import os
import signal
import subprocess
import sys
import threading

PI_HOST = "dogmate@192.168.0.28"
PROJECT_DIR = os.path.dirname(os.path.abspath(__file__))
TESTSOUND_DIR = os.path.join(PROJECT_DIR, "testsound")
WEB_LOG = os.path.join(PROJECT_DIR, "web_app.log")

# 노이즈성 폴링/정적 조회만 제외 (나머지 모든 앱/디바이스 이벤트는 전부 표시)
WEB_IGNORE = (
    "GET /api/v1/devices/commands/pending",
    "POST /api/v1/devices/telemetry",
    "GET /api/v1/app/status",
    "GET /api/v1/app/telemetry/history",
    "GET /api/v1/app/events",
)

GREEN = "\033[92m"
YELLOW = "\033[93m"
CYAN = "\033[96m"
RED = "\033[91m"
DIM = "\033[2m"
BOLD = "\033[1m"
RESET = "\033[0m"

_print_lock = threading.Lock()


def safe_print(msg):
    with _print_lock:
        print(msg, flush=True)


def format_rpi_line(text):
    if "🔓" in text or "열림" in text:
        return f"{GREEN}{BOLD}[RPi] {text}{RESET}"
    if "🔒" in text or "닫힘" in text:
        return f"{YELLOW}{BOLD}[RPi] {text}{RESET}"
    if any(k in text for k in ("Command", "Speaker", "알림음", "ALERT", "YAMNet", "Vision AI", "Cloud", "Night LED", "1단계")):
        return f"{CYAN}{BOLD}[RPi] {text}{RESET}"
    if any(k in text for k in ("Error", "실패", "Warning")):
        return f"{RED}[RPi] {text}{RESET}"
    if "[Telemetry]" in text:
        return f"{DIM}[RPi] {text}{RESET}"
    return f"[RPi] {text}"


def format_web_line(text):
    if "AppVoice" in text or "testsound" in text:
        return f"{GREEN}{BOLD}[Web] {text}{RESET}"
    if any(k in text for k in ("/api/v1/app/feed", "/api/v1/app/voice", "/api/v1/devices/events/bark", "/api/v1/devices/commands/ack")):
        return f"{CYAN}{BOLD}[Web] {text}{RESET}"
    if any(k in text for k in (" 500 ", " 400 ", " 404 ", "Error", "Traceback")):
        return f"{RED}[Web] {text}{RESET}"
    return f"[Web] {text}"


def stream_rpi():
    cmd = [
        "ssh",
        "-o",
        "StrictHostKeyChecking=no",
        "-o",
        "BatchMode=yes",
        PI_HOST,
        "sudo journalctl -u dogmate -f -n 15 -o cat",
    ]
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    try:
        for line in iter(proc.stdout.readline, ""):
            text = line.rstrip()
            if text:
                safe_print(format_rpi_line(text))
    finally:
        if proc.poll() is None:
            proc.terminate()


def stream_web():
    if not os.path.exists(WEB_LOG):
        return
    cmd = ["tail", "-n", "15", "-f", WEB_LOG]
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
    try:
        for line in iter(proc.stdout.readline, ""):
            text = line.rstrip()
            if not text:
                continue
            if any(ig in text for ig in WEB_IGNORE) and " 200 " in text or any(ig in text for ig in WEB_IGNORE) and " 201 " in text:
                continue
            safe_print(format_web_line(text))
    finally:
        if proc.poll() is None:
            proc.terminate()


def main():
    os.makedirs(TESTSOUND_DIR, exist_ok=True)
    safe_print("=" * 72)
    safe_print("🐶 DogMate 실시간 전체 이벤트 모니터 (버퍼링 없음)")
    safe_print(f"📁 앱 녹음 저장 폴더: {TESTSOUND_DIR}")
    safe_print("⏹️  종료: Ctrl+C")
    safe_print("=" * 72)

    t_rpi = threading.Thread(target=stream_rpi, daemon=True)
    t_web = threading.Thread(target=stream_web, daemon=True)
    t_rpi.start()
    t_web.start()

    def handle_sigint(sig, frame):
        safe_print("\n👋 모니터를 종료합니다.")
        sys.exit(0)

    signal.signal(signal.SIGINT, handle_sigint)
    t_rpi.join()


if __name__ == "__main__":
    main()

import os
import shutil
import tempfile
import subprocess
import requests

def play_audio_file(audio_path_or_url):
    """
    지정된 오디오 파일 경로 또는 웹 다운로드 URL의 음성을 키트 스피커로 재생합니다.
    (리눅스/라즈베리파이: aplay/pygame + ffmpeg 자동 변환, macOS: afplay 자동 지원)
    """
    temp_file = None
    converted_wav = None
    target_path = audio_path_or_url

    try:
        # HTTP URL인 경우 임시 파일로 다운로드
        if audio_path_or_url.startswith("http://") or audio_path_or_url.startswith("https://"):
            print(f"📥 [Speaker] 클라우드 음성 파일 다운로드 중...")
            res = requests.get(
                audio_path_or_url,
                headers={"ngrok-skip-browser-warning": "true"},
                timeout=10,
            )
            if res.status_code == 200:
                with tempfile.NamedTemporaryFile(suffix=".audio", delete=False) as f:
                    f.write(res.content)
                    temp_file = f.name
                    target_path = temp_file
            else:
                print(f"❌ [Speaker Error] 오디오 다운로드 실패: HTTP {res.status_code}")
                return False

        print(f"🔊 [Speaker] 음성 메시지 스피커 재생 시작: {target_path}")

        # 1. macOS 환경: 내장 afplay 명령어로 즉시 사운드 출력
        if os.uname().sysname == "Darwin":
            subprocess.run(["afplay", target_path], check=False)
            print("✅ [Speaker] 음성 재생 완료 (macOS afplay)")
            return True

        # 2. Linux / 라즈베리파이 환경: 필요 시 ffmpeg로 표준 PCM WAV 변환 후 aplay 재생
        play_path = target_path
        if shutil.which("ffmpeg"):
            with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as wf:
                converted_wav = wf.name
            conv = subprocess.run(
                ["ffmpeg", "-y", "-i", target_path, "-acodec", "pcm_s16le", "-ar", "16000", "-ac", "1", converted_wav],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=10,
            )
            if conv.returncode == 0 and os.path.exists(converted_wav) and os.path.getsize(converted_wav) > 44:
                play_path = converted_wav

        try:
            subprocess.run(["amixer", "-M", "-c", "Headphones", "sset", "PCM", "100%"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            subprocess.run(["aplay", "-D", "plughw:Headphones,0", play_path], check=True)
            print("✅ [Speaker] 음성 재생 완료 (Linux aplay, 저음량 모드)")
            return True
        except (subprocess.SubprocessError, FileNotFoundError):
            try:
                subprocess.run(["aplay", play_path], check=True)
                return True
            except Exception:
                pass

        # 3. Pygame 폴백
        try:
            import pygame
            pygame.mixer.init()
            pygame.mixer.music.load(target_path)
            pygame.mixer.music.play()
            while pygame.mixer.music.get_busy():
                pass
            print("✅ [Speaker] 음성 재생 완료 (pygame.mixer)")
            return True
        except Exception as pe:
            print(f"⚠️ [Speaker Warning] 하드웨어 오디오 드라이버 부재, 음성 수신 확인만 처리: {pe}")
            return True

    except Exception as e:
        print(f"❌ [Speaker Error] 음성 재생 중 오류 발생: {e}")
        return False
    finally:
        for p in (temp_file, converted_wav):
            if p and os.path.exists(p):
                try:
                    os.remove(p)
                except OSError:
                    pass


def play_alert_tone(duration_sec=0.25, count=1, freq_hz=880, gap_sec=0.15):
    """
    부저 대신 3.5mm 스피커로 부드러운 사인파 알림음(WAV)을 count회 재생합니다.
    """
    import math
    import struct
    import wave

    sample_rate = 16000
    tone_samples = max(1, int(sample_rate * max(0.05, float(duration_sec))))
    gap_samples = max(0, int(sample_rate * max(0.0, float(gap_sec))))
    fade_samples = min(int(sample_rate * 0.015), tone_samples // 3)
    amplitude = 31000  # 16-bit PCM 범위(32767) 내 최대 출력 진폭

    pcm_frames = bytearray()
    for idx in range(max(1, int(count))):
        for n in range(tone_samples):
            env = 1.0
            if fade_samples > 0:
                if n < fade_samples:
                    env = n / fade_samples
                elif n >= tone_samples - fade_samples:
                    env = (tone_samples - 1 - n) / fade_samples
            val = int(amplitude * env * math.sin(2.0 * math.pi * freq_hz * n / sample_rate))
            pcm_frames.extend(struct.pack("<h", val))
        if idx < count - 1 and gap_samples > 0:
            pcm_frames.extend(b"\x00\x00" * gap_samples)

    wav_path = None
    try:
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as wf:
            wav_path = wf.name
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(sample_rate)
            w.writeframes(bytes(pcm_frames))

        if os.uname().sysname == "Darwin":
            subprocess.run(["afplay", wav_path], check=False)
            print(f"🔔 [Speaker] 알림음 {count}회 재생 완료 (macOS afplay)")
            return True

        try:
            subprocess.run(["amixer", "-M", "-c", "Headphones", "sset", "PCM", "100%"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            subprocess.run(["aplay", "-D", "plughw:Headphones,0", wav_path], check=True)
            print(f"🔔 [Speaker] 알림음 {count}회 재생 완료 (Linux aplay)")
            return True
        except (subprocess.SubprocessError, FileNotFoundError):
            subprocess.run(["aplay", wav_path], check=True)
            print(f"🔔 [Speaker] 알림음 {count}회 재생 완료 (aplay default)")
            return True
    except Exception as e:
        print(f"❌ [Speaker Error] 알림음 재생 실패: {e}")
        return False
    finally:
        if wav_path and os.path.exists(wav_path):
            try:
                os.remove(wav_path)
            except OSError:
                pass


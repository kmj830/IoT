import os
import random
import re
import shutil
import subprocess
import tempfile
import wave

try:
    import numpy as np
    NUMPY_AVAILABLE = True
except ImportError:
    NUMPY_AVAILABLE = False

# YAMNet TFLite 런타임 확인
try:
    import tflite_runtime.interpreter as tflite
    TFLITE_AVAILABLE = True
except ImportError:
    try:
        import tensorflow.lite as tflite
        TFLITE_AVAILABLE = True
    except ImportError:
        TFLITE_AVAILABLE = False

from hardware.config import BARK_CONFIDENCE_THRESHOLD

# AudioSet 클래스 인덱스 (YAMNet 모델 기준)
# 69: Dog, 70: Bark, 71: Yip, 72: Howl, 73: Bow-wow, 74: Growling, 75: Whimper (dog)
DOG_BARK_CLASS_INDICES = [69, 70, 71, 72, 73, 74, 75]
YAMNET_EXPECTED_SAMPLES = 15600  # 0.975s * 16000Hz

DEFAULT_YAMNET_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models", "yamnet.tflite"
)


def _detect_alsa_capture_device():
    """USB 마이크 ALSA 캡처 디바이스를 자동 탐색합니다."""
    if not shutil.which("arecord"):
        return None
    try:
        out = subprocess.check_output(["arecord", "-l"], text=True, stderr=subprocess.DEVNULL)
        # 예: "card 2: Device [USB Composite Device], device 0: USB Audio [USB Audio]"
        m = re.search(r"card\s+(\d+):\s*([^\s\[]+).*?device\s+(\d+):", out, re.DOTALL)
        if m:
            card_name = m.group(2)
            dev_idx = m.group(3)
            return f"plughw:CARD={card_name},DEV={dev_idx}"
    except Exception:
        pass
    return "default"


def record_audio_16k(duration_sec=1):
    """
    USB 마이크로 실제 16kHz Mono 오디오(15600 샘플)를 녹음하여 float32 배열[-1.0, 1.0]로 반환합니다.
    """
    if not NUMPY_AVAILABLE or not shutil.which("arecord"):
        return None

    device = _detect_alsa_capture_device()
    if not device:
        return None

    tmp_wav = None
    try:
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
            tmp_wav = tf.name

        cmd = [
            "arecord",
            "-D", device,
            "-f", "S16_LE",
            "-r", "16000",
            "-c", "1",
            "-d", str(duration_sec),
            "-q",
            tmp_wav,
        ]
        res = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=duration_sec + 4)
        if res.returncode != 0 or not os.path.exists(tmp_wav):
            return None

        with wave.open(tmp_wav, "rb") as wf:
            raw = wf.readframes(YAMNET_EXPECTED_SAMPLES)

        audio = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
        if len(audio) < YAMNET_EXPECTED_SAMPLES:
            audio = np.pad(audio, (0, YAMNET_EXPECTED_SAMPLES - len(audio)))
        else:
            audio = audio[:YAMNET_EXPECTED_SAMPLES]
        return audio
    except Exception as e:
        print(f"[Audio Capture Error] USB 마이크 녹음 실패: {e}")
        return None
    finally:
        if tmp_wav and os.path.exists(tmp_wav):
            try:
                os.remove(tmp_wav)
            except OSError:
                pass


class YamnetBarkDetector:
    """
    라즈베리파이 3B 엣지 환경에 최적화된 Google YAMNet 경량화 짖음 분류기
    - USB 마이크 오디오 수집 (16kHz mono, 15600 samples)
    - 0.975초 윈도우 TFLite 추론 (~170ms)
    """
    def __init__(self, model_path=DEFAULT_YAMNET_PATH):
        self.model_path = model_path
        self.interpreter = None
        self._init_model()

    def _init_model(self):
        if TFLITE_AVAILABLE and self.model_path and os.path.exists(self.model_path):
            try:
                self.interpreter = tflite.Interpreter(model_path=self.model_path)
                self.interpreter.allocate_tensors()
                print(f"🧠 [Edge AI] YAMNet TFLite 모델 로드 완료: {self.model_path}")
            except Exception as e:
                print(f"⚠️ [Edge AI Warning] YAMNet 모델 로드 실패: {e}")

    def classify_audio_stream(self, audio_data=None):
        """
        오디오 스트림을 입력받아 반려견 짖음 여부와 신뢰도(0.0~1.0)를 반환합니다.
        실제 TFLite 모델과 마이크가 있을 때는 순수 실측 오디오로만 추론합니다.
        """
        if self.interpreter is not None and NUMPY_AVAILABLE:
            if audio_data is None:
                audio_data = record_audio_16k(duration_sec=1)

            if audio_data is not None:
                try:
                    input_details = self.interpreter.get_input_details()
                    output_details = self.interpreter.get_output_details()

                    waveform = np.array(audio_data, dtype=np.float32).flatten()
                    if len(waveform) < YAMNET_EXPECTED_SAMPLES:
                        waveform = np.pad(waveform, (0, YAMNET_EXPECTED_SAMPLES - len(waveform)))
                    else:
                        waveform = waveform[:YAMNET_EXPECTED_SAMPLES]

                    self.interpreter.set_tensor(input_details[0]['index'], waveform)
                    self.interpreter.invoke()

                    scores = self.interpreter.get_tensor(output_details[0]['index'])
                    mean_scores = np.mean(scores, axis=0)

                    max_bark_score = max(float(mean_scores[idx]) for idx in DOG_BARK_CLASS_INDICES)
                    is_bark = max_bark_score >= BARK_CONFIDENCE_THRESHOLD
                    print(f"🧠 [YAMNet AI] 실제 오디오 추론 결과: 짖음={is_bark}, 신뢰도={max_bark_score:.3f}")
                    return is_bark, round(max_bark_score, 3)
                except Exception as e:
                    print(f"[Edge AI Error] 추론 중 오류: {e}")
                    return False, 0.0

            # TFLite가 활성화된 라즈베리파이에서 마이크 녹음이 실패한 경우 가짜 경보를 울리지 않음
            return False, 0.0

        # 시뮬레이션 추론 모드 (TFLite 미설치 Mac 개발/테스트 환경 전용)
        sim_conf = round(random.uniform(0.78, 0.94), 2)
        return True, sim_conf


# 싱글톤 감지기 인스턴스
_detector = YamnetBarkDetector()


def analyze_audio_for_bark(audio_buffer=None):
    """
    사운드 센서 트리거 시 즉시 호출되는 편의 함수
    """
    return _detector.classify_audio_stream(audio_buffer)

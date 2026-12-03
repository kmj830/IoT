import io
import os
import time
import random

try:
    import numpy as np
    from PIL import Image, ImageDraw
    VISION_BASE_AVAILABLE = True
except ImportError:
    np = None
    Image = None
    ImageDraw = None
    VISION_BASE_AVAILABLE = False

try:
    import tflite_runtime.interpreter as tflite
    TFLITE_AVAILABLE = True
except ImportError:
    try:
        import tensorflow.lite as tflite
        TFLITE_AVAILABLE = True
    except ImportError:
        tflite = None
        TFLITE_AVAILABLE = False

try:
    import cv2
    OPENCV_AVAILABLE = True
except ImportError:
    cv2 = None
    OPENCV_AVAILABLE = False

from hardware.config import DOORWAY_ROI_BOX, DOG_DETECTION_THRESHOLD

DEFAULT_SSD_MODEL_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models", "ssd_mobilenet_v1.tflite"
)
DEFAULT_LABELS_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models", "coco_labels.txt"
)


class DogDoorwayObjectDetector:
    """
    짓음 확정 시 캡처된 1장 이미지에서 COCO SSD MobileNet TFLite로
    강아지(dog) 여부 및 현관문 ROI 내 위치 여부를 판별합니다. (RPi 3B 약 0.3~0.4초 소요)
    """

    def __init__(self, model_path=DEFAULT_SSD_MODEL_PATH, labels_path=DEFAULT_LABELS_PATH):
        self.model_path = model_path
        self.labels_path = labels_path
        self.interpreter = None
        self.labels = []
        self.input_index = None
        self.output_details = None
        self._init_model()

    def _init_model(self):
        if self.labels_path and os.path.exists(self.labels_path):
            with open(self.labels_path, "r", encoding="utf-8") as f:
                self.labels = [line.strip() for line in f.readlines()]

        if TFLITE_AVAILABLE and tflite is not None and self.model_path and os.path.exists(self.model_path):
            try:
                self.interpreter = tflite.Interpreter(model_path=self.model_path)
                self.interpreter.allocate_tensors()
                self.input_index = self.interpreter.get_input_details()[0]["index"]
                self.output_details = self.interpreter.get_output_details()
                print(f"🐶 [Edge AI] COCO SSD MobileNet 객체 탐지 모델 로드 완료: {self.model_path}")
            except Exception as e:
                print(f"⚠️ [Edge AI Warning] SSD MobileNet 모델 로드 실패: {e}")
                self.interpreter = None

    def _get_label(self, class_id: int) -> str:
        if not self.labels:
            return str(class_id)
        # COCO labelmap.txt 첫 줄이 '???'인 경우 오프셋 +1
        idx = class_id + 1 if self.labels[0] == "???" else class_id
        if 0 <= idx < len(self.labels):
            return self.labels[idx]
        return str(class_id)

    def analyze_image(self, image_bytes: bytes, roi_box=DOORWAY_ROI_BOX, min_score=DOG_DETECTION_THRESHOLD):
        result = {
            "dog_detected": False,
            "in_doorway_roi": False,
            "dog_confidence": 0.0,
            "top_label": None,
            "annotated_bytes": image_bytes,
            "inference_ms": 0.0,
        }
        if not (VISION_BASE_AVAILABLE and self.interpreter is not None and image_bytes):
            return result

        try:
            orig = Image.open(io.BytesIO(image_bytes)).convert("RGB")
            w, h = orig.size
            resized = orig.resize((300, 300))
            input_tensor = np.expand_dims(np.array(resized, dtype=np.uint8), axis=0)

            t0 = time.time()
            self.interpreter.set_tensor(self.input_index, input_tensor)
            self.interpreter.invoke()
            result["inference_ms"] = round((time.time() - t0) * 1000.0, 1)

            boxes = self.interpreter.get_tensor(self.output_details[0]["index"])[0]
            classes = self.interpreter.get_tensor(self.output_details[1]["index"])[0]
            scores = self.interpreter.get_tensor(self.output_details[2]["index"])[0]

            rx1, ry1, rx2, ry2 = roi_box
            draw = ImageDraw.Draw(orig)
            # 현관문 ROI 구역 표시 (노란 테두리)
            draw.rectangle(
                [int(rx1 * w), int(ry1 * h), int(rx2 * w), int(ry2 * h)],
                outline=(255, 215, 0),
                width=2,
            )
            draw.text((int(rx1 * w) + 6, max(4, int(ry1 * h) + 4)), "DOORWAY ROI", fill=(255, 215, 0))

            best_top_score = 0.0
            for i in range(len(scores)):
                score = float(scores[i])
                if score < 0.25:
                    continue
                lbl = self._get_label(int(classes[i]))
                if score > best_top_score:
                    best_top_score = score
                    result["top_label"] = f"{lbl} ({int(score * 100)}%)"

                ymin, xmin, ymax, xmax = [float(v) for v in boxes[i]]
                bx1, by1, bx2, by2 = int(xmin * w), int(ymin * h), int(xmax * w), int(ymax * h)

                if lbl == "dog" and score >= min_score:
                    result["dog_detected"] = True
                    if score > result["dog_confidence"]:
                        result["dog_confidence"] = round(score, 3)

                    cx = (xmin + xmax) / 2.0
                    cy = (ymin + ymax) / 2.0
                    in_roi = (rx1 <= cx <= rx2) and (ry1 <= cy <= ry2)
                    if in_roi:
                        result["in_doorway_roi"] = True
                        color = (0, 230, 118)
                        tag = f"DOG {int(score * 100)}% [DOORWAY]"
                    else:
                        color = (255, 145, 0)
                        tag = f"DOG {int(score * 100)}%"
                    draw.rectangle([bx1, by1, bx2, by2], outline=color, width=3)
                    draw.text((bx1 + 4, max(4, by1 + 4)), tag, fill=color)
                elif lbl == "person" and score >= 0.45:
                    draw.rectangle([bx1, by1, bx2, by2], outline=(100, 181, 246), width=2)
                    draw.text((bx1 + 4, max(4, by1 + 4)), f"PERSON {int(score * 100)}%", fill=(100, 181, 246))

            buf = io.BytesIO()
            orig.save(buf, format="JPEG", quality=88)
            result["annotated_bytes"] = buf.getvalue()
        except Exception as e:
            print(f"⚠️ [Vision AI Error] 객체 탐지 중 오류: {e}")

        return result


_dog_detector = DogDoorwayObjectDetector()


def detect_dog_in_doorway(image_bytes: bytes, roi_box=DOORWAY_ROI_BOX, min_score=DOG_DETECTION_THRESHOLD):
    """짖음 발생 시 캡처된 이미지에서 강아지 및 현관 구역 여부를 판별합니다."""
    return _dog_detector.analyze_image(image_bytes, roi_box=roi_box, min_score=min_score)


class DoorwayRoiMotionDetector:
    """기존 호환성 유지를 위한 ROI 모션 감지기 클래스"""

    def __init__(self, roi_box=DOORWAY_ROI_BOX, stay_threshold_sec=5.0):
        self.roi_box = roi_box
        self.stay_threshold_sec = stay_threshold_sec
        self.pacing_start_time = None
        self.subtractor = None
        if OPENCV_AVAILABLE:
            try:
                self.subtractor = cv2.createBackgroundSubtractorMOG2(history=30, varThreshold=25, detectShadows=False)
            except Exception:
                pass

    def process_frame(self, frame):
        if not OPENCV_AVAILABLE or frame is None or self.subtractor is None:
            return False, 0.0, 0.0
        h, w = frame.shape[:2]
        x1, y1, x2, y2 = int(self.roi_box[0] * w), int(self.roi_box[1] * h), int(self.roi_box[2] * w), int(self.roi_box[3] * h)
        roi = frame[y1:y2, x1:x2]
        if roi.size == 0:
            return False, 0.0, 0.0
        fg_mask = self.subtractor.apply(roi)
        motion_ratio = cv2.countNonZero(fg_mask) / float((x2 - x1) * (y2 - y1))
        now = time.time()
        if motion_ratio >= 0.05:
            if self.pacing_start_time is None:
                self.pacing_start_time = now
            duration = now - self.pacing_start_time
            if duration >= self.stay_threshold_sec:
                return True, round(duration, 1), round(motion_ratio, 2)
        else:
            self.pacing_start_time = None
        return False, 0.0, round(motion_ratio, 2)

    def simulate_pacing_detection(self):
        return True, round(random.uniform(5.5, 9.8), 1), round(random.uniform(0.12, 0.35), 2)


_roi_detector = DoorwayRoiMotionDetector()


def check_doorway_pacing(frame=None, simulate=False):
    if simulate or not OPENCV_AVAILABLE or frame is None:
        return _roi_detector.simulate_pacing_detection()
    return _roi_detector.process_frame(frame)

"""
Route Riot - YOLO11 Person Detector
Implements real-time passenger detection using Ultralytics YOLO11n.
Filters strictly for the 'person' class (COCO ID: 0).

Licensing:
- Ultralytics YOLO11 is licensed under the AGPL-3.0 License.
  For commercial applications without source code disclosure, an Enterprise license
  from Ultralytics is required.
- Pretrained weights were trained on the COCO (Common Objects in Context) dataset.
"""

import logging
from pathlib import Path
from typing import List, Tuple, Optional
import numpy as np
import cv2

try:
    from ultralytics import YOLO
except ImportError as err:
    raise ImportError("Ultralytics is required. Install via: pip install ultralytics") from err

from computer_vision.schema.result import PersonDetection

logger = logging.getLogger("route_riot.cv.detection")


class ModelLoadError(Exception):
    """Raised when model weights cannot be found, loaded, or parsed."""
    pass


class PersonDetector:
    """
    Ultralytics YOLO11n wrapper configured specifically for passenger detection.
    Restricted strictly to the 'person' class.
    """

    PERSON_CLASS_ID = 0  # COCO dataset class 0 = 'person'

    def __init__(
        self,
        model_path: str = "yolo11n.pt",
        conf_threshold: float = 0.48,
        iou_threshold: float = 0.40,
        imgsz: Optional[int] = None,
        device: Optional[str] = None,
    ):
        self.model_path = model_path
        self.conf_threshold = conf_threshold
        self.iou_threshold = iou_threshold
        if device is None or device == "auto":
            try:
                import torch
                self.device = "cuda" if torch.cuda.is_available() else "cpu"
            except Exception:
                self.device = "cpu"
        else:
            self.device = device

        # Adaptive resolution: 384 on GPU, 320 on CPU for 2x faster edge inference
        if imgsz is None:
            self.imgsz = 384 if self.device == "cuda" else 320
        else:
            self.imgsz = imgsz
        self.model: Optional[YOLO] = None

        self._load_model()

    def _load_model(self) -> None:
        """
        Loads the YOLO11 model using the official Ultralytics mechanism.
        Catches corrupted or invalid file errors and provides clear diagnostics.
        """
        # Resolve local weights relative to computer_vision dir if needed
        model_file = Path(self.model_path)
        if not model_file.is_file():
            cv_dir = Path(__file__).parent.parent
            candidate = cv_dir / self.model_path
            if candidate.is_file():
                self.model_path = str(candidate)
            elif (cv_dir / "yolo11n.pt").is_file():
                self.model_path = str(cv_dir / "yolo11n.pt")

        logger.info(f"Loading YOLO11 detector from: {self.model_path} (Device: {self.device})")
        try:
            # Ultralytics will auto-download 'yolo11n.pt' if file does not exist locally
            self.model = YOLO(self.model_path)
            # Verify the model has classes
            if not hasattr(self.model, "names") or self.PERSON_CLASS_ID not in self.model.names:
                raise ModelLoadError("Loaded model does not contain standard COCO person class.")
            logger.info(f"YOLO11 model loaded successfully. Target class: '{self.model.names[self.PERSON_CLASS_ID]}'")
        except Exception as exc:
            error_msg = f"Failed to initialize YOLO11 model at '{self.model_path}': {str(exc)}"
            logger.error(error_msg)
            raise ModelLoadError(error_msg) from exc

    def detect(self, frame: np.ndarray) -> Tuple[List[PersonDetection], int]:
        """
        Performs inference on a single video frame.
        Filters strictly for person detections meeting the confidence threshold.
        Returns:
            Tuple[List[PersonDetection], int]: list of detections and instantaneous count.
        """
        if self.model is None:
            raise ModelLoadError("YOLO model is not initialized.")

        if frame is None or frame.size == 0:
            return [], 0

        # Execute inference:
        # - classes=[0] restricts NMS and predictions to 'person' only
        # - verbose=False prevents noisy terminal logs per frame
        results = self.model.predict(
            source=frame,
            classes=[self.PERSON_CLASS_ID],
            conf=self.conf_threshold,
            iou=self.iou_threshold,
            imgsz=self.imgsz,
            device=self.device,
            verbose=False,
        )

        detections: List[PersonDetection] = []
        if not results or len(results) == 0:
            return detections, 0

        result = results[0]
        boxes = result.boxes

        if boxes is None or len(boxes) == 0:
            return detections, 0

        raw_candidates = []
        for box in boxes:
            cls_id = int(box.cls[0].item())
            if cls_id != self.PERSON_CLASS_ID:
                continue

            conf = float(box.conf[0].item())
            if conf < self.conf_threshold:
                continue

            # Coordinates [x1, y1, x2, y2]
            xyxy = box.xyxy[0].cpu().numpy().astype(int)
            x1, y1, x2, y2 = xyxy
            w = x2 - x1
            h = y2 - y1
            if w < 25 or h < 45:
                continue
            raw_candidates.append({
                "bbox": (int(x1), int(y1), int(x2), int(y2)),
                "conf": conf,
                "area": w * h,
                "centroid": (int((x1 + x2) / 2), int((y1 + y2) / 2))
            })

        # Hierarchical Containment Suppression (Anti-Duplicate head/torso)
        raw_candidates.sort(key=lambda item: item["area"], reverse=True)
        kept_candidates = []
        for cand in raw_candidates:
            cx1, cy1, cx2, cy2 = cand["bbox"]
            c_area = cand["area"]
            is_duplicate = False
            for parent in kept_candidates:
                px1, py1, px2, py2 = parent["bbox"]
                ix1 = max(cx1, px1)
                iy1 = max(cy1, py1)
                ix2 = min(cx2, px2)
                iy2 = min(cy2, py2)
                if ix2 > ix1 and iy2 > iy1:
                    inter = (ix2 - ix1) * (iy2 - iy1)
                    if (inter / c_area > 0.55) or (inter / (c_area + parent["area"] - inter) > 0.35):
                        is_duplicate = True
                        break
            if not is_duplicate:
                kept_candidates.append(cand)

        for c in kept_candidates:
            detections.append(
                PersonDetection(
                    bbox=c["bbox"],
                    confidence=round(c["conf"], 3),
                    track_id=None,
                    centroid=c["centroid"],
                )
            )

        instantaneous_count = len(detections)
        return detections, instantaneous_count

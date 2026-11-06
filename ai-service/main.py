# -*- coding: utf-8 -*-
"""
路安智巡 AI 推理服务 (FastAPI)
- 真实模式: 加载 YOLO11 训练好的权重 (.pt) 推理
- 未配置/未找到模型: /health 明确返回 model_loaded=false, /detect 返回 503
  绝不用随机结果冒充真实推理。
接口契约以本文件中的 Pydantic 模型为准。
"""
import base64
import io
import os
import uuid
from pathlib import Path
from typing import List, Optional

from fastapi import FastAPI, HTTPException
from PIL import Image
from pydantic import BaseModel

app = FastAPI(title="路安智巡 AI 推理服务", version="1.0.0")

PROJECT_ROOT = Path(__file__).resolve().parents[1]

# 任务 -> 模型权重路径。默认跟随仓库目录，不依赖启动命令所在位置。
# damage: yolo11m @512 (best_m512.pt, mAP@0.5≈0.573)
_configured_model = Path(
    os.environ.get(
        "DAMAGE_MODEL_PATH",
        PROJECT_ROOT / "models" / "damage" / "best_m512.pt",
    )
).expanduser()
if not _configured_model.is_absolute():
    _configured_model = PROJECT_ROOT / _configured_model

MODEL_PATHS = {
    "damage": str(_configured_model.resolve()),
}
# 推理分辨率：模型均为 512 训练，显式传入避免回退到默认 640 掉精度
IMG_SIZE = int(os.environ.get("IMG_SIZE", "512"))
MODEL_VERSION = os.environ.get("MODEL_VERSION", "1.0.0")
CONF = float(os.environ.get("CONF_THRESHOLD", "0.15"))
IOU = float(os.environ.get("IOU_THRESHOLD", "0.45"))

_models = {}


def model_file_error(path: str) -> Optional[str]:
    """返回模型文件不可用的原因；文件正常时返回 None。"""
    p = Path(path)
    if not p.is_file():
        return "模型文件不存在"
    try:
        with p.open("rb") as f:
            head = f.read(80)
        if head.startswith(b"version https://git-lfs.github.com/spec/"):
            return "检测到 Git LFS 指针，请先执行 git lfs pull"
    except OSError as exc:
        return f"无法读取模型文件: {exc}"
    if p.stat().st_size < 1024 * 1024:
        return "模型文件异常偏小，可能尚未下载完成"
    return None


def get_model(task: str):
    """懒加载；模型文件缺失返回 None（明确表示未交付）"""
    if task in _models:
        return _models[task]
    path = MODEL_PATHS.get(task, "")
    if not path or model_file_error(path):
        return None
    from ultralytics import YOLO  # 延迟导入, 未装依赖也能起 /health
    m = YOLO(path)
    m.to("cuda:0" if os.environ.get("USE_CUDA", "0") == "1" else "cpu")
    _models[task] = m
    return m


class DetectRequest(BaseModel):
    image_base64: str


class DetectItem(BaseModel):
    className: str
    classIndex: int
    confidence: float
    x1: int
    y1: int
    x2: int
    y2: int
    width: int
    height: int


class DetectResponse(BaseModel):
    requestId: str
    model: str
    version: str
    simulated: bool
    results: List[DetectItem]


@app.get("/health")
def health():
    status = {}
    for task, path in MODEL_PATHS.items():
        error = model_file_error(path)
        status[task] = {
            "configured": bool(path),
            "file_exists": bool(path) and os.path.isfile(path),
            "ready": error is None,
            "size_bytes": os.path.getsize(path) if path and os.path.isfile(path) else 0,
            "error": error,
            "loaded": task in _models,
        }
    return {
        "status": "ok",
        "model_version": MODEL_VERSION,
        "models": status,
        "device": "cuda:0" if os.environ.get("USE_CUDA", "0") == "1" else "cpu",
    }


@app.post("/detect", response_model=DetectResponse)
def detect(req: DetectRequest):
    model = get_model("damage")
    if model is None:
        error = model_file_error(MODEL_PATHS.get("damage", ""))
        raise HTTPException(
            status_code=503,
            detail=f"病害模型不可用: {error or '路径未配置'}; 路径={MODEL_PATHS.get('damage')}",
        )
    try:
        raw = base64.b64decode(req.image_base64)
        img = Image.open(io.BytesIO(raw)).convert("RGB")
    except Exception:
        raise HTTPException(status_code=400, detail="图片解码失败, 需为合法 base64 图片")

    preds = model.predict(img, conf=CONF, iou=IOU, imgsz=IMG_SIZE, verbose=False)
    items: List[DetectItem] = []
    w, h = img.size
    for r in preds:
        names = r.names
        for b in r.boxes:
            x1, y1, x2, y2 = [int(v) for v in b.xyxy[0].tolist()]
            items.append(DetectItem(
                className=names[int(b.cls[0])],
                classIndex=int(b.cls[0]),
                confidence=round(float(b.conf[0]), 4),
                x1=x1, y1=y1, x2=x2, y2=y2, width=w, height=h,
            ))
    return DetectResponse(
        requestId=str(uuid.uuid4()),
        model=os.path.basename(MODEL_PATHS["damage"]),
        version=MODEL_VERSION,
        simulated=False,
        results=items,
    )


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=int(os.environ.get("PORT", "8300")))

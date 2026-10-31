# -*- coding: utf-8 -*-
"""路安智巡摄像头网关：拉取 RTSP/HTTP 视频源并推送检测帧。"""
from __future__ import annotations

import threading
import time
from dataclasses import dataclass, field
from typing import Optional
from urllib.parse import quote, urlsplit, urlunsplit

import cv2
import requests
import uvicorn
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel


app = FastAPI(title="路安智巡摄像头网关", version="1.0.0")


class SourceRequest(BaseModel):
    cameraId: str
    connectionType: str
    sourceUrl: str
    username: Optional[str] = None
    password: Optional[str] = None


class StartRequest(SourceRequest):
    ingestUrl: str
    ingestToken: str
    frameIntervalSeconds: float = 3


@dataclass
class StreamWorker:
    request: StartRequest
    stop_event: threading.Event = field(default_factory=threading.Event)
    thread: Optional[threading.Thread] = None
    frames: int = 0
    failures: int = 0
    last_error: Optional[str] = None
    last_frame_at: Optional[float] = None

    def start(self) -> None:
        self.thread = threading.Thread(target=self._run, name=f"camera-{self.request.cameraId}", daemon=True)
        self.thread.start()

    def stop(self) -> None:
        self.stop_event.set()
        if self.thread and self.thread.is_alive():
            self.thread.join(timeout=5)

    def _run(self) -> None:
        interval = max(0.5, float(self.request.frameIntervalSeconds))
        capture = None
        while not self.stop_event.is_set():
            started = time.monotonic()
            try:
                frame, capture = read_frame(self.request, capture)
                ok, encoded = cv2.imencode(".jpg", frame, [cv2.IMWRITE_JPEG_QUALITY, 88])
                if not ok:
                    raise RuntimeError("JPEG 编码失败")
                response = requests.post(
                    self.request.ingestUrl,
                    headers={"X-Camera-Token": self.request.ingestToken},
                    files={"file": ("camera-frame.jpg", encoded.tobytes(), "image/jpeg")},
                    timeout=30,
                )
                body = response.json()
                if response.status_code != 200 or body.get("code") != 0:
                    raise RuntimeError(body.get("msg") or f"backend HTTP {response.status_code}")
                self.frames += 1
                self.last_error = None
                self.last_frame_at = time.time()
            except Exception as exc:  # 网络/摄像头异常后持续重连
                self.failures += 1
                self.last_error = str(exc)
                if capture is not None:
                    capture.release()
                    capture = None
                self.stop_event.wait(2)
            elapsed = time.monotonic() - started
            if elapsed < interval:
                self.stop_event.wait(interval - elapsed)
        if capture is not None:
            capture.release()


streams: dict[str, StreamWorker] = {}


def authenticated_url(source: SourceRequest) -> str:
    if not source.username or "@" in urlsplit(source.sourceUrl).netloc:
        return source.sourceUrl
    parts = urlsplit(source.sourceUrl)
    user = quote(source.username, safe="")
    password = quote(source.password or "", safe="")
    netloc = f"{user}:{password}@{parts.netloc}"
    return urlunsplit((parts.scheme, netloc, parts.path, parts.query, parts.fragment))


def open_capture(source: SourceRequest) -> cv2.VideoCapture:
    cap = cv2.VideoCapture(authenticated_url(source), cv2.CAP_FFMPEG)
    cap.set(cv2.CAP_PROP_OPEN_TIMEOUT_MSEC, 10000)
    cap.set(cv2.CAP_PROP_READ_TIMEOUT_MSEC, 10000)
    if not cap.isOpened():
        cap.release()
        raise RuntimeError("无法打开视频源，请检查地址、账号和网络连通性")
    return cap


def http_snapshot(source: SourceRequest):
    auth = (source.username, source.password or "") if source.username else None
    response = requests.get(source.sourceUrl, auth=auth, timeout=10,
                            headers={"Accept": "image/jpeg,image/png,*/*"})
    response.raise_for_status()
    content_type = response.headers.get("Content-Type", "")
    if "image" not in content_type and not response.content.startswith((b"\xff\xd8", b"\x89PNG")):
        raise RuntimeError("HTTP 地址未返回单帧图片，请配置快照地址或 RTSP 地址")
    return cv2.imdecode(__import__("numpy").frombuffer(response.content, dtype="uint8"), cv2.IMREAD_COLOR)


def read_frame(source: SourceRequest, capture=None):
    if source.connectionType == "http":
        try:
            frame = http_snapshot(source)
            if frame is None:
                raise RuntimeError("HTTP 图片解码失败")
            return frame, capture
        except Exception:
            pass
    if capture is None or not capture.isOpened():
        capture = open_capture(source)
    ok, frame = capture.read()
    if not ok or frame is None:
        capture.release()
        raise RuntimeError("读取视频帧失败")
    return frame, capture


@app.get("/health")
def health():
    return {"status": "ok", "activeStreams": len(streams)}


@app.post("/sources/test")
def test_source(source: SourceRequest):
    capture = None
    try:
        frame, capture = read_frame(source, None)
        height, width = frame.shape[:2]
        return {
            "connected": True,
            "width": width,
            "height": height,
            "message": "视频源可连接",
        }
    except Exception as exc:
        raise HTTPException(status_code=502, detail=str(exc))
    finally:
        if capture is not None:
            capture.release()


@app.post("/sources/start")
def start_source(request: StartRequest):
    if request.connectionType not in ("rtsp", "http"):
        raise HTTPException(status_code=400, detail="网关仅支持 rtsp/http 视频源")
    old = streams.pop(request.cameraId, None)
    if old:
        old.stop()
    worker = StreamWorker(request)
    streams[request.cameraId] = worker
    worker.start()
    return {"started": True, "cameraId": request.cameraId}


@app.delete("/sources/{camera_id}")
def stop_source(camera_id: str):
    worker = streams.pop(camera_id, None)
    if worker:
        worker.stop()
    return {"stopped": True, "cameraId": camera_id}


@app.get("/sources")
def list_sources():
    return [
        {
            "cameraId": camera_id,
            "frames": worker.frames,
            "failures": worker.failures,
            "lastError": worker.last_error,
            "lastFrameAt": worker.last_frame_at,
            "running": bool(worker.thread and worker.thread.is_alive()),
        }
        for camera_id, worker in streams.items()
    ]


if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8400)

# -*- coding: utf-8 -*-
"""
路安智巡 —— 模拟监控摄像头推流脚本
=================================
项目暂无真实摄像头接入条件，本脚本定期从道路图像库(RDD2022)抽取图片，
以"监控摄像头"身份调用后端 /api/detect 接口，模拟摄像头持续抓拍上传，
从而驱动 检测记录 / 道路问题 / 工单 全链路产生真实数据，便于 Web / 鸿蒙端演示。

前置：
    pip install requests

用法：
    python simulate_camera.py                              # 默认循环推流，间隔 8s
    python simulate_camera.py --once                       # 只推一张
    python simulate_camera.py --interval 5 --count 20   # 每 5s 一张，共 20 张
    python simulate_camera.py --camera-id 8 --interval 3  # 绑定指定模拟摄像头
    python simulate_camera.py --image-dir D:/RDD2022/yolo/images/val
    python simulate_camera.py --base-url http://localhost:8081 --user admin --password Luan2026
    python simulate_camera.py --damage-dir D:/RDD2022/yolo/images/val

行为说明：
    - 从道路病害图源目录抽取图片并调用病害检测接口；
    - 若后端已启用摄像头模块(/api/cameras 可用)，脚本会随机选一个摄像头带上 cameraId 上传，
      后端会自动把该设备标记为在线并更新"最近上传时间"；
    - 若摄像头模块未启用，则退化为不带 cameraId 的普通上传，依旧能灌入检测记录。
"""
import os
import sys
import time
import random
import argparse
import glob

try:
    import requests
except ImportError:
    sys.exit("缺少依赖 requests，请先执行: pip install requests")

BASE_URL = os.environ.get("LUAN_BASE_URL", "http://localhost:8081")
USER = os.environ.get("LUAN_USER", "admin")
PASSWORD = os.environ.get("LUAN_PASSWORD", "Luan2026")
INTERVAL = 8
DAMAGE_DIR = os.environ.get("LUAN_DAMAGE_DIR", r"D:/RDD2022/yolo/images/val")


def login(base_url, user, password):
    r = requests.post(f"{base_url}/api/auth/login",
                    json={"username": user, "password": password}, timeout=10)
    r.raise_for_status()
    data = r.json()
    if data.get("code") != 0:
        raise RuntimeError("登录失败: " + str(data))
    return data["data"]["token"]


def fetch_cameras(base_url, token):
    """返回摄像头列表(list of dict)，模块未启用时返回 None"""
    try:
        r = requests.get(f"{base_url}/api/cameras",
                         headers={"Authorization": "Bearer " + token}, timeout=10)
        if r.status_code != 200:
            return None
        body = r.json()
        if body.get("code") != 0:
            return None
        d = body.get("data")
        if isinstance(d, list):
            return d
        if isinstance(d, dict):
            return d.get("list") or []
        return []
    except Exception:
        return None


def register_camera(base_url, token, code="CAM-DEMO", name="演示监控点", location="示例路 K12+300"):
    """无摄像头时自动注册一个, 使脚本从零即可推流(真实数据, 非模拟)"""
    try:
        r = requests.post(f"{base_url}/api/cameras",
                         headers={"Authorization": "Bearer " + token},
                         json={"cameraCode": code, "name": name, "location": location},
                         timeout=10)
        if r.status_code == 200 and r.json().get("code") == 0:
            print(f">>> 已自动注册摄像头 {code}")
            return r.json()["data"]
    except Exception as e:
        print(f"[WARN] 自动注册摄像头失败: {e}")
    return None


def pick_image(image_dir):
    files = glob.glob(os.path.join(image_dir, "**", "*.jpg"), recursive=True)
    if not files:
        files = glob.glob(os.path.join(image_dir, "**", "*.png"), recursive=True)
    if not files:
        raise RuntimeError(f"图片目录为空: {image_dir}")
    return random.choice(files)


def fetch_details(base_url, token, record_id):
    """上传后回查该记录的检测框数量(详情异步写入, 故再拉一次)"""
    try:
        r = requests.get(f"{base_url}/api/detect/{record_id}",
                         headers={"Authorization": "Bearer " + token}, timeout=10)
        if r.status_code == 200:
            d = r.json().get("data") or {}
            return len(d.get("details") or [])
    except Exception:
        pass
    return 0


def upload_once(base_url, token, image_path, camera=None):
    with open(image_path, "rb") as f:
        files = {"file": (os.path.basename(image_path), f, "image/jpeg")}
        data = {}
        if camera:
            data["cameraId"] = str(camera["id"])
        r = requests.post(f"{base_url}/api/detect",
                         headers={"Authorization": "Bearer " + token},
                         files=files, data=data, timeout=30)
    body = r.json()
    if body.get("code") != 0:
        raise RuntimeError("上传失败: " + str(body))
    rec = body["data"]
    rid = rec["id"]
    n = fetch_details(base_url, token, rid)   # 回查真实框数量
    mode = "模拟" if rec.get("simulated") else "真实"
    cam = f" camera#{camera['id']}" if camera else ""
    print(f"[OK] damage{cam} recordId={rid} risk={rec.get('riskLevel')} "
          f"model={rec.get('modelName')}({mode}) boxes={n} time={rec.get('createTime')}")
    return rec


def main():
    ap = argparse.ArgumentParser(description="模拟监控摄像头推流")
    ap.add_argument("--base-url", default=BASE_URL)
    ap.add_argument("--user", default=USER)
    ap.add_argument("--password", default=PASSWORD)
    ap.add_argument("--image-dir", default=None, help="图源目录(等同于 --damage-dir)")
    ap.add_argument("--damage-dir", default=None, help="病害任务图源目录")
    ap.add_argument("--interval", type=float, default=INTERVAL)
    ap.add_argument("--count", type=int, default=0, help="上传次数, 0=无限循环")
    ap.add_argument("--once", action="store_true", help="只上传一次")
    ap.add_argument("--camera-id", default=None, help="绑定到指定摄像头ID")
    ap.add_argument("--camera-code", default=None, help="绑定到指定设备编号")
    args = ap.parse_args()

    # 合并最终使用的图源目录
    image_dir = DAMAGE_DIR
    if args.damage_dir:
        image_dir = args.damage_dir
    if args.image_dir:
        image_dir = args.image_dir
    print(f">>> 病害图源: {image_dir}")

    print(f">>> 登录 {args.base_url} as {args.user} ...")
    token = login(args.base_url, args.user, args.password)

    cameras = fetch_cameras(args.base_url, token)
    if cameras is None:
        cameras = []

    if args.camera_id or args.camera_code:
        target = None
        for c in cameras:
            if args.camera_id and str(c.get("id")) == str(args.camera_id):
                target = c
                break
            if args.camera_code and c.get("cameraCode") == args.camera_code:
                target = c
                break
        if not target:
            raise RuntimeError("未找到指定摄像头，请检查 --camera-id / --camera-code")
        cameras = [target]
        print(f">>> 已绑定摄像头 {target.get('cameraCode')} (id={target.get('id')})")

    if not cameras:
        print(">>> 无已注册摄像头, 自动注册一个(CAM-DEMO)以便推流")
        c = register_camera(args.base_url, token)
        cameras = [c] if c else []
    else:
        print(f">>> 已加载 {len(cameras)} 个摄像头, 将随机带上 cameraId 上传")

    i = 0
    try:
        while True:
            img = pick_image(image_dir)
            cam = cameras[0] if (args.camera_id or args.camera_code) else (random.choice(cameras) if cameras else None)
            try:
                upload_once(args.base_url, token, img, cam)
            except Exception as e:
                print(f"[ERR] {e}")
            i += 1
            if args.once or (args.count and i >= args.count):
                break
            time.sleep(args.interval)
    except KeyboardInterrupt:
        print("\n>>> 已停止")


if __name__ == "__main__":
    main()

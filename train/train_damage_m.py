# -*- coding: utf-8 -*-
"""
路安智巡 - 道路病害模型【升级版】训练脚本 (RDD2022 -> YOLO11m)
目标: 在 RTX 4060 8GB 上用 yolo11m 把检测精度/召回率推到更高水平。
运行:
  C:/Users/20528/AppData/Local/Programs/Python/Python310/python.exe D:/luan-zhixun/train/train_damage_m.py
说明:
  - 用本地已有的 yolo11m.pt (40MB) 作预训练权重
  - imgsz=512 / batch=8 / amp=True: 8GB 显存安全, 实测应 < 7.5GB
  - copy_paste=0.5 + close_mosaic=15: 针对道路小目标(裂缝)提升召回
  - 输出 best.pt 复制到 D:/luan-zhixun/models/damage/best_m.pt (保留 n 版为 best_n.pt)
"""
import os
import time
import shutil

os.environ.setdefault("KMP_DUPLICATE_LIB_OK", "TRUE")

from ultralytics import YOLO

DATA = "D:/RDD2022/yolo/data.yaml"
WEIGHT = "D:/RDD2022/权重/yolo11m.pt"
PROJECT = "D:/luan-zhixun/train/runs"
NAME = "damage_m100"
OUT_DIR = "D:/luan-zhixun/models/damage"

EPOCHS = 100
IMGSZ = 512
BATCH = 8
DEVICE = 0


def main():
    t0 = time.time()
    print("=" * 60)
    print("道路病害模型【升级版 yolo11m】训练启动")
    print(f"  数据: {DATA}")
    print(f"  预训练权重: {WEIGHT}")
    print(f"  epochs={EPOCHS} imgsz={IMGSZ} batch={BATCH} device={DEVICE}")
    print(f"  copy_paste=0.5 close_mosaic=15 (小目标召回增强)")
    print("=" * 60)

    model = YOLO(WEIGHT)

    results = model.train(
        data=DATA,
        epochs=EPOCHS,
        imgsz=IMGSZ,
        batch=BATCH,
        device=DEVICE,
        workers=2,
        optimizer="auto",
        lr0=0.01,
        lrf=0.01,
        cos_lr=True,
        amp=True,
        patience=30,
        seed=42,
        copy_paste=0.5,      # 小目标增强: 复制粘贴正样本
        close_mosaic=15,     # 比默认更晚关闭 mosaic, 小目标学得更好
        project=PROJECT,
        name=NAME,
        exist_ok=True,
        save=True,
        plots=True,
        val=True,
        verbose=True,
    )

    best = os.path.join(PROJECT, NAME, "weights", "best.pt")
    print("=" * 60)
    print("训练完成")
    print(f"  best.pt: {best}")
    print(f"  耗时: {(time.time() - t0) / 3600:.2f} 小时")

    if os.path.exists(best):
        os.makedirs(OUT_DIR, exist_ok=True)
        dst = os.path.join(OUT_DIR, "best_m.pt")
        shutil.copy2(best, dst)
        print(f"  已复制为: {dst}")

        # 独立验证, 输出 mAP 与各类 AP
        m = YOLO(dst)
        metrics = m.val(data=DATA, imgsz=IMGSZ, batch=BATCH, device=DEVICE, split="val")
        try:
            map50 = float(metrics.box.map50)
            map5095 = float(metrics.box.map)
            print(f"  mAP@0.5     = {map50:.4f}")
            print(f"  mAP@0.5:0.95 = {map5095:.4f}")
        except Exception as e:
            print("  指标解析失败:", e)
        print("  各类 AP@0.5:")
        try:
            names = metrics.names
            for i, ap in enumerate(metrics.box.ap50):
                print(f"    {names[i]}: {float(ap):.4f}")
        except Exception as e:
            print("   ", e)
    print("=" * 60)


if __name__ == "__main__":
    main()

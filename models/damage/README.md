# 道路病害模型

本目录中的权重随仓库一起发布，并通过 Git LFS 管理。AI 推理服务会根据 `ai-service/main.py` 的位置自动定位这里，不需要手动复制模型或修改盘符路径。

| 文件 | 用途 | 大小 | SHA-256 |
|---|---|---:|---|
| `best_m512.pt` | 默认主模型，YOLO11m，训练分辨率 512 | 120,816,014 B | `C55FF00E03D1ABEF75E700B68D26C997125621DC7E3E2D7E3A02623DEB165C92` |
| `best_n.pt` | 轻量模型，可用于低资源环境 | 15,952,737 B | `3C64409918E432B3D777D238DCE02E45A52E16CE3E8137DA66F2DA9B19A7D83F` |

## 使用方式

首次获取仓库：

```powershell
git lfs install
git clone <仓库地址>
cd <仓库目录>
git lfs pull
```

启动后在 `http://localhost:8300/health` 检查：

```json
{
  "models": {
    "damage": {
      "file_exists": true,
      "ready": true,
      "error": null
    }
  }
}
```

如果 `error` 提示 Git LFS 指针，请在仓库根目录执行 `git lfs pull`。不要通过 GitHub 网页的 “Download ZIP” 获取模型；ZIP 可能只包含 LFS 指针。

切换到轻量模型：

```powershell
$env:DAMAGE_MODEL_PATH="models\damage\best_n.pt"
```

相对路径以仓库根目录为基准。也可以传入绝对路径。

## 校验

PowerShell：

```powershell
Get-FileHash models\damage\best_m512.pt -Algorithm SHA256
Get-FileHash models\damage\best_n.pt -Algorithm SHA256
```

## 许可与用途

模型基于 RDD2022 数据训练。RDD2022 按原数据集许可仅用于学术研究和比赛；Ultralytics YOLO 遵循 AGPL-3.0。公开分发、商业部署或二次训练前，请自行确认数据集许可、Ultralytics 许可和比赛规则。

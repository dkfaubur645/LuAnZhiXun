# 路安智巡

基于 HarmonyOS、Spring Boot、YOLO 和视觉大模型的道路病害识别与风险治理平台。

系统覆盖以下流程：

```text
摄像头/图片采集
      ↓
YOLO 病害定位
      ↓
视觉大模型 + RAG 规范复核
      ↓
双检分流
      ├─ 双方确认有病害 → 自动派单 → 维修 → 模型复检 → 管理员复检 → 闭环
      ├─ 单方检出/结论冲突/存疑 → 人工风险审核 → 人工派单 → 后续闭环
      └─ 双方确认无异常 → 仅保留检测记录
```

## 1. 系统组成

| 部分 | 技术 | 默认端口 | 作用 |
|---|---|---:|---|
| 鸿蒙客户端 | HarmonyOS 6.0、ArkTS、ArkUI、API 20 | 无 | 巡检、记录、风险审核、工单和管理 |
| Web 管理后台 | Vue 3.5、Element Plus、Vite 5 | 8090 | 管理员使用的浏览器后台 |
| 业务后端 | Java 17、Spring Boot 3.4.5、MyBatis-Plus | 8081 | 鉴权、检测记录、风险评估、工单、RAG 和统计 |
| YOLO 推理服务 | Python、FastAPI、Ultralytics 8.3.235 | 8300 | 道路病害目标检测 |
| 视觉大模型 | Spring AI、DashScope OpenAI 兼容接口 | 无 | 读取原图并进行二次复核 |
| 数据库 | MySQL 8.0 | 3306 | 用户、检测、问题、工单、知识库等数据 |
| 模拟摄像头 | Python HTTP 服务 + 浏览器面板 | 8899 | 从本地图片文件夹顺序推流 |
| 真实摄像头网关 | Python、OpenCV、FastAPI | 8400 | 拉取 RTSP/HTTP 视频源并向后端推帧 |

正常启动顺序：

```text
MySQL → AI 推理服务 8300 → Spring Boot 8081 → Web 8090 / HarmonyOS App
```

## 2. 快速启动

本文命令以 Windows PowerShell 为例。以下命令均在仓库根目录执行，不依赖固定的盘符或安装路径。

### 2.1 获取代码、模型与环境准备

模型权重已放在仓库的 `models/damage/` 目录，并通过 Git LFS 管理。首次使用先安装 Git LFS 再克隆；已经克隆的项目若模型显示为文本指针，执行一次 `git lfs pull`：

```powershell
git lfs install
git clone <你的 GitHub 仓库地址>
cd <仓库目录>
git lfs pull
```

模型会直接随仓库内容获取，不需要手工拖到任何文件夹。GitHub 不允许普通 Git 文件超过 100 MB，因此不要绕过 `.gitattributes` 直接上传 `best_m512.pt`。

建议安装以下软件：

| 软件 | 建议版本 | 用途 |
|---|---|---|
| JDK | 17 | 编译和运行 Spring Boot |
| Maven | 3.9+ | 构建后端 JAR |
| MySQL | 8.0+ | 业务数据库 |
| Python | 3.10 或更高 | AI 服务、摄像头网关和模拟脚本 |
| Node.js | 18+ | Web 管理后台 |
| DevEco Studio | 6.0.0.858 或兼容版本 | HarmonyOS 开发与模拟器 |
| IntelliJ IDEA | 2024+ | 后端开发，可选 |
| VS Code | 最新版 | Python 和 Vue 开发，可选 |
| MySQL Workbench 或 Navicat | 最新版 | 导入 SQL、查看数据，可选 |

检查环境：

```powershell
java -version
mvn -version
mysql --version
python --version
node -v
npm -v
```

### 2.2 初始化数据库

1. 确认 MySQL 已启动。
2. 在项目根目录执行：

```powershell
cmd /c "mysql -uroot -p < sql\init.sql"
cmd /c "mysql -uroot -p luan_zhixun < sql\rag.sql"
```

第一条脚本创建数据库和核心业务表，第二条创建 RAG 知识文档表与分块表。

后端首次连接空数据库时会自动创建以下账号，密码均为 `Luan2026`：

| 账号 | 角色 | 说明 |
|---|---|---|
| `admin` | 管理员 | Web 和鸿蒙管理端 |
| `repairer` | 处置员 | 鸿蒙工单处置 |
| `repairer2` | 处置员 | 鸿蒙工单处置 |
| `repairer3` | 处置员 | 鸿蒙工单处置 |

系统不支持自助注册。需要新增账号时，应由管理员在后端数据层或管理功能中维护。

### 2.3 启动 AI 推理服务

首次运行：

```powershell
cd ai-service
py -3 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
```

也可以直接双击仓库根目录的 `StartAIService.bat`。启动器会根据自身位置定位模型，不会因仓库换了盘符而失效。

如需切换到轻量模型或使用 GPU，可选设置：

```powershell
$env:DAMAGE_MODEL_PATH="models\damage\best_n.pt"
$env:USE_CUDA="1"
```

启动服务：

```powershell
python -m uvicorn main:app --host 0.0.0.0 --port 8300
```

验证：

```powershell
Invoke-RestMethod http://localhost:8300/health
```

`status=ok` 且 `models.damage.ready=true` 表示模型可用。如果出现 `git lfs pull`，说明当前拿到的是 LFS 指针而不是真实权重。第一次真实推理会加载权重，耗时可能比后续请求长。

说明：

- 当前默认模型是 `models/damage/best_m512.pt`。
- 模型路径默认根据 `ai-service/main.py` 的位置计算，从任何工作目录启动都能找到仓库内模型。
- 如果 `ready=false`，检测请求会明确失败，不会返回伪造结果。
- 后端可自动拉起 AI 服务；默认使用 `PATH` 中的 `python`，也可通过 `AI_PYTHON` 和 `AI_SERVICE_DIR` 覆盖。

### 2.4 启动业务后端

首次构建：

```powershell
cd backend
mvn -DskipTests package
```

设置数据库和视觉模型配置：

```powershell
$env:DB_PASSWORD="你的 MySQL root 密码"
$env:JWT_SECRET="至少32字节的随机字符串"
$env:AI_MODE="real"
$env:AI_BASE_URL="http://localhost:8300"
$env:VISION_API_KEY="你的阿里云百炼 API Key"
```

`VISION_API_KEY` 只放在当前终端环境变量、操作系统环境变量或 CI/CD Secret 中。不要写入 `application.yml`、源码、截图、命令行提交记录或 `.env` 文件后提交。公开仓库只保留空占位 `${VISION_API_KEY:}`。

启动 JAR：

```powershell
java -jar target\luan-backend-1.0.0.jar
```

也可以开发模式启动：

```powershell
mvn spring-boot:run
```

验证：

```powershell
Invoke-RestMethod -Method Post `
  -Uri http://localhost:8081/api/auth/login `
  -ContentType "application/json" `
  -Body '{"username":"admin","password":"Luan2026"}'
```

返回 `code=0` 且有 `token` 即表示数据库、账号和后端正常。

如果没有配置 `VISION_API_KEY`，YOLO 检测仍可运行，但视觉大模型复核不可用。完成双检演示前需要配置有效的视觉模型 Key。

### 2.5 启动 Web 管理后台

首次安装依赖：

```powershell
cd admin-vue
npm install
```

启动开发服务器：

```powershell
npm run dev
```

浏览器打开：

```text
http://127.0.0.1:8090/
```

默认登录账号：

```text
admin
Luan2026
```

开发服务器会把 `/api` 和 `/uploads` 代理到 `http://localhost:8081`。如果后端在其他电脑：

```powershell
$env:BACKEND="http://192.168.1.20:8081"
npm run dev
```

生产构建：

```powershell
npm run build
```

构建结果位于 `admin-vue\dist`。生产部署时需要由 Nginx 或其他静态服务器把 `/api` 和 `/uploads` 反向代理到后端。

### 2.6 运行 HarmonyOS 客户端

1. 安装 DevEco Studio。
2. 在 DevEco Studio 中打开仓库内的 `harmony` 目录。
3. 等待项目 Sync 完成。
4. 在 Device Manager 中创建或启动 API 20 模拟器。
5. 选择 `entry` 模块并运行。

当前工程目标：

```text
HarmonyOS 6.0.0
API 20
```

默认后端地址配置在：

```text
harmony\entry\src\main\ets\common\ApiClient.ets
```

当前开发机使用：

```text
http://172.20.10.2:8081
```

换电脑时，将该地址改成运行后端的电脑局域网 IP。模拟器里的 `localhost` 指的是模拟器自身，不能直接访问电脑上的 8081。

命令行构建 HAP：

```powershell
cd harmony
$env:DEVECO_SDK_HOME="D:\DevEco Studio\sdk"
& "D:\DevEco Studio\tools\hvigor\bin\hvigorw.bat" `
  --mode module `
  -p product=default `
  -p buildMode=debug `
  assembleHap `
  --no-daemon
```

产物：

```text
harmony\entry\build\default\outputs\default\entry-default-unsigned.hap
```

如果在真机安装，需要在 DevEco Studio 中配置签名。模拟器调试可以不使用正式签名。

### 2.7 使用模拟摄像头页面

没有真实摄像头时使用此方式。

1. 确认后端 8081 和 AI 服务 8300 已启动。
2. 双击项目根目录的 `StartCameraSim.bat`。
3. 浏览器会自动打开：

```text
http://127.0.0.1:8899/index.html
```

4. 点击页面中的“拖入道路图片文件夹，或点击选择目录”。
5. 自己选择任意包含 jpg、jpeg 或 png 的图片文件夹。
6. 确认后端地址为 `http://localhost:8081`。
7. 选择摄像头设备，点击“开始推流”。

页面支持：

- 选择文件夹或拖拽文件夹
- 单帧上传
- 连续推流
- 暂停和继续
- 停止
- 自动压缩超大图片
- 失败重试
- 查看缩略图和推流日志

关闭启动器窗口或按 `Ctrl+C` 即可停止网页服务。

命令行方式仍然可用：

```powershell
cd <仓库根目录>
python simulate_camera.py --image-dir "你的图片文件夹" --base-url http://localhost:8081 --interval 3
```

### 2.8 连接真实摄像头

只有使用真实 RTSP 或 HTTP 摄像头时才需要启动摄像头网关。

```powershell
cd camera-gateway
python -m pip install -r requirements.txt
python main.py
```

默认端口为 8400。随后在 Web 管理端“监控设备”中录入摄像头：

| 配置 | 示例 |
|---|---|
| 接入方式 | RTSP 或 HTTP |
| 视频源 | `rtsp://用户名:密码@192.168.1.20:554/Streaming/Channels/101` |
| 抽帧间隔 | 3 秒 |

网关负责从摄像头拉流，Spring Boot 负责业务与检测。摄像头连接参数和管理方式可在 Web 管理后台的“监控设备”页面配置。

## 3. 文件夹说明

项目根目录可以按“业务系统、AI 能力、输入设备、资料与模型”四类理解：

- 业务系统：`backend`、`admin-vue`、`harmony`
- AI 能力：`ai-service`、`models`、`train`
- 输入设备：`camera-sim`、`camera-gateway`
- 数据：`sql`

| 文件夹 | 作用 | 主要内容 | 主要开发工具 |
|---|---|---|---|
| `backend` | Spring Boot 业务后端，也是系统业务中枢 | 用户鉴权、检测记录、问题审核、风险评估、派单、工单流转、RAG 检索和统计数据 | IntelliJ IDEA、Maven、JDK 17 |
| `ai-service` | YOLO 推理服务 | 加载训练好的模型，对外提供 `/health` 和 `/detect` 接口，默认端口 8300 | VS Code、Python |
| `admin-vue` | Web 管理后台 | 运行总览、问题与风险评估、工单流转、检测记录、监控设备和知识库页面，默认端口 8090 | VS Code、Node.js、npm |
| `harmony` | HarmonyOS 移动客户端 | 现场拍照检测、巡检历史、工单接单、维修上传、风险审核和管理功能 | DevEco Studio |
| `camera-sim` | 本地模拟摄像头控制台 | 选择本地图片文件夹、单帧上传和连续推流，默认端口 8899 | 浏览器、Python |
| `camera-gateway` | 真实摄像头拉流网关 | 从 RTSP/HTTP 视频源抽帧，并上传给 Spring Boot，默认端口 8400 | VS Code、Python、OpenCV |
| `models` | 已训练的 YOLO 模型文件 | `models/damage/best_m512.pt` 是当前主模型，`best_n.pt` 是早期轻量模型 | 不需要编辑 |
| `sql` | 数据库建表和升级脚本 | `init.sql` 创建核心业务表，`rag.sql` 创建知识库表，`alter_*.sql` 用于旧数据库升级 | MySQL Workbench、Navicat |
| `train` | 模型训练工程 | YOLO11m 训练脚本，包括数据增强、训练、验证和权重导出 | Python、Ultralytics |
| `__pycache__` | Python 自动生成的字节码缓存 | `*.pyc` 缓存文件 | Python 自动生成 |

几个容易混淆的目录：

- `backend/uploads` 保存检测原图和维修图片，属于运行时业务数据。删除后，历史记录中的图片会无法打开。
- `backend/target` 是 Maven 编译生成的 `classes` 和 JAR，不是源码。执行 `mvn clean` 后会重新生成。
- `admin-vue/node_modules` 是 npm 安装的依赖，文件多且可以在新电脑上重新执行 `npm install`。
- `admin-vue/dist` 是 Web 生产构建结果，执行 `npm run build` 后生成。
- `harmony/entry/build`、`harmony/.hvigor` 和 `harmony/oh_modules` 是 DevEco Studio 的构建与依赖目录。
- `ai-service/.ai_launched_pid` 和 `ai_service.log` 是后端自动拉起 AI 服务时生成的运行文件。
- `ppt-work`、`video-work`、`camera-sim.zip` 是本地制作或重复打包产物，已被 `.gitignore` 排除，不属于运行源码。

根目录重要文件：

| 文件 | 作用 |
|---|---|
| `README.md` | 本文档 |
| `.gitattributes` | 指定 Git LFS 权重和跨平台换行规则 |
| `.gitignore` | 排除密钥、日志、缓存、构建产物和本地制作文件 |
| `StartAIService.bat` | 一键启动 AI 推理服务 |
| `StartCameraSim.bat` | 一键启动模拟摄像头网页 |
| `simulate_camera.py` | 命令行模拟推流脚本 |

## 4. 各模块目录结构

### 4.1 backend

```text
backend/
├── src/main/java/com/luan/
│   ├── common/       统一返回、JWT、异常和用户上下文
│   ├── config/       Spring Security、跨域、静态资源等配置
│   ├── controller/   REST 接口
│   ├── dto/          接口请求和返回对象
│   ├── entity/       MySQL 实体
│   ├── launcher/     自动拉起 AI 服务
│   ├── mapper/       MyBatis-Plus 数据访问
│   └── service/      检测、风险、RAG、工单和统计业务
├── src/main/resources/
│   ├── application.yml
│   └── knowledge/     RAG 内置知识文档
├── uploads/           检测和维修图片，运行时生成
├── target/            Maven 构建产物
├── test_api.py        用户侧接口测试
└── test_admin_flow.py 管理侧流程测试
```

### 4.2 ai-service

```text
ai-service/
├── main.py            FastAPI 的 /health 和 /detect
└── requirements.txt   Python 依赖
```

### 4.3 admin-vue

```text
admin-vue/
├── src/
│   ├── components/    双检结论等复用组件
│   ├── composables/   自动刷新逻辑
│   ├── views/         总览、风险、工单、记录、设备和知识库页面
│   ├── api.js         后端接口封装
│   ├── router.js      页面路由
│   └── theme.css      全局样式
├── vite.config.js     8090 端口和后端代理
└── package.json       npm 依赖和启动命令
```

`node_modules` 和 `dist` 都是生成目录，不需要作为源码发送。

### 4.4 harmony

```text
harmony/
├── AppScope/          应用名称、图标和全局资源
├── entry/
│   └── src/main/ets/
│       ├── common/          API 客户端、令牌和服务地址
│       ├── entryability/    应用生命周期
│       ├── model/           数据结构
│       ├── pages/           登录、首页、图片证据、上报页
│       └── view/            检测、历史、风险、工单和管理页面
├── hvigor/            HarmonyOS 构建配置
└── entry/build/       HAP 构建产物
```

`\.hvigor` 和 `oh_modules` 是 DevEco Studio 的生成目录。

### 4.5 camera-sim

```text
camera-sim/
├── index.html   模拟摄像头网页
└── start.py     本地 HTTP 服务和浏览器启动入口
```

### 4.6 camera-gateway

```text
camera-gateway/
├── main.py              RTSP/HTTP 拉流和帧推送
└── requirements.txt     OpenCV、FastAPI 等依赖
```

### 4.7 models、sql 和 train

```text
models/damage/
├── README.md      模型用途、调用方式和许可说明
├── best_m512.pt   当前默认模型，约 115 MB，使用 Git LFS
└── best_n.pt      轻量模型，约 15 MB，使用 Git LFS

sql/
├── init.sql       核心业务表
├── rag.sql        RAG 表
└── alter_*.sql    旧数据库升级脚本

train/
└── train_damage_m.py  当前模型训练脚本
```

## 5. 系统使用流程

### 5.1 管理员

管理员可以通过 Web 管理后台或鸿蒙管理员端使用系统。

1. 登录管理员账号 `admin`。
2. 在“运行总览”查看检测量、风险分布和工单状态。
3. 在“风险审核”查看双检冲突、单方检出或存疑记录。
4. 查看原图、YOLO 检测框、大模型结论和 RAG 规范依据。
5. 确认需要维修后选择处置员并派单。
6. 在“工单处置”查看维修进度、维修照片和模型复核结果。
7. 模型复核通过后执行人工复检，通过则工单终止，驳回则返工。
8. 在“检测记录”查看全部巡检帧和双检证据。
9. 在“管理中心”维护摄像头、账号和知识库文档。

### 5.2 处置员

处置员使用鸿蒙客户端。

1. 使用 `repairer`、`repairer2` 或 `repairer3` 登录。
2. 打开“工单”，查看分配给自己的工单。
3. 点击“接单维修”。
4. 上传维修后的现场照片并填写维修说明。
5. 后端再次执行 YOLO 和视觉大模型复核。
6. 模型判断仍有病害时自动退回返工；通过后进入管理员人工复检。

### 5.3 双检分流规则

| YOLO 结果 | 大模型结果 | 系统动作 |
|---|---|---|
| 有病害 | 确认有病害 | 自动选择未闭环工单少于 3 个的处置员，派单时限 24 小时 |
| 无病害 | 确认有病害 | 进入人工风险审核 |
| 有病害 | 判定无病害 | 进入人工风险审核 |
| 有病害 | 存疑 | 进入人工风险审核 |
| 无病害 | 存疑 | 进入人工风险审核 |
| 无病害 | 确认无异常 | 只保留检测记录，不创建问题 |

如果没有可用处置员，系统保留问题，等待管理员人工派单。

### 5.4 RAG 知识库

管理员可上传 PDF、DOCX、Markdown 或 TXT 规范文档。后端会：

1. 提取正文并分块。
2. 使用 `text-embedding-v4` 生成 1024 维向量。
3. 使用 BM25、向量相似度和关键词重排进行混合检索。
4. 把 Top-3 条文注入视觉大模型 Prompt。
5. 把引用来源回写到检测记录和问题记录。

Embedding 远程服务不可用时，系统会使用本地向量和 BM25 回退，知识检索链路仍然可用。

## 6. 构建与检查

### 6.1 后端

```powershell
cd backend
mvn clean package
```

### 6.2 Web

```powershell
cd admin-vue
npm run build
```

### 6.3 HarmonyOS

推荐使用 DevEco Studio：

```text
File → Open → <仓库目录>\harmony
Sync
Run 'entry'
```

### 6.4 Python 服务语法检查

```powershell
python -m py_compile ai-service/main.py
python -m py_compile camera-gateway/main.py
python -m py_compile camera-sim/start.py
```

## 7. 接口概览

所有需要登录的接口使用：

```http
Authorization: Bearer <token>
```

| 方法 | 路径 | 作用 |
|---|---|---|
| POST | `/api/auth/login` | 登录 |
| GET | `/api/auth/me` | 当前用户 |
| POST | `/api/detect` | 上传图片并启动双检 |
| GET | `/api/detect` | 检测记录分页 |
| GET | `/api/detect/{id}` | 检测详情、目标框和 AI 结论 |
| POST | `/api/issues` | 人工上报问题 |
| GET | `/api/issues` | 风险审核列表 |
| POST | `/api/issues/{id}/assess` | 规则风险评估 |
| POST | `/api/issues/{id}/review` | 人工审核通过或无需维修 |
| POST | `/api/issues/{id}/order` | 管理员派单 |
| GET | `/api/orders` | 工单列表 |
| POST | `/api/orders/{id}/start` | 接单 |
| POST | `/api/orders/{id}/submit-repair` | 上传维修结果 |
| POST | `/api/orders/{id}/manual-review` | 管理员人工复检 |
| GET | `/api/cameras` | 摄像头列表 |
| POST | `/api/cameras` | 新增摄像头 |
| POST | `/api/cameras/{id}/frames` | 设备帧上传 |
| GET | `/api/knowledge/stats` | RAG 运行状态 |
| POST | `/api/knowledge/documents` | 上传知识文档 |
| POST | `/api/knowledge/search` | 检索测试 |
| GET | `/api/stats/overview` | 统计数据 |

完整接口字段可从各 Controller 的 DTO 和接口注解查看，也可以启动后访问 Spring Boot 注册的接口。

## 8. 配置项

### 8.1 后端

主要配置位于：

```text
backend\src\main\resources\application.yml
```

| 环境变量 | 默认值 | 说明 |
|---|---|---|
| `DB_PASSWORD` | `123456` | MySQL 密码 |
| `DB_HOST` | `localhost` | MySQL 地址 |
| `DB_PORT` | `3307` | MySQL 端口；使用 3306 时设为 `3306` |
| `DB_NAME` | `luan_zhixun` | 数据库名称 |
| `DB_USERNAME` | `root` | 数据库用户名 |
| `JWT_SECRET` | 开发默认值 | 生产环境必须覆盖 |
| `AI_MODE` | `real` | `real` 调用真实推理服务 |
| `AI_BASE_URL` | `http://localhost:8300` | YOLO 服务地址 |
| `AI_PYTHON` | `python` | 后端自动拉起 AI 服务时使用的 Python 命令 |
| `AI_SERVICE_DIR` | `../ai-service` | 相对后端工作目录的 AI 服务目录 |
| `AI_USE_CUDA` | `1` | `1` 使用 CUDA，`0` 使用 CPU |
| `VISION_API_KEY` | 空 | 视觉大模型 API Key |
| `VISION_MODEL` | `qwen3.8-flash` | 视觉大模型 |
| `VISION_BASE_URL` | DashScope 兼容端点 | 可替换其他兼容模型 |
| `VISION_ENABLED` | `true` | 是否向视觉模型发送图片 |
| `AI_REVIEW_ENABLED` | `true` | 是否启用大模型二次复核 |
| `AI_REVIEW_EMPTY_FRAME` | `true` | 空帧是否也送大模型查漏检 |
| `CAMERA_GATEWAY_URL` | `http://localhost:8400` | 真实摄像头网关地址 |
| `CAMERA_INGEST_SELF_URL` | `http://localhost:8081` | 网关访问后端的地址 |
| `CAMERA_FRAME_INTERVAL` | `3` | 真实摄像头抽帧间隔 |
| `RAG_EMBEDDING_MODEL` | `text-embedding-v4` | Embedding 模型 |
| `RAG_TOP_K` | `3` | 注入 Prompt 的规范条数 |

### 8.2 鸿蒙服务地址

文件：

```text
harmony\entry\src\main\ets\common\ApiClient.ets
```

修改：

```typescript
const DEFAULT_BASE_URL: string = 'http://你的电脑局域网IP:8081';
```

Web 管理后台通过 Vite 代理访问后端，HarmonyOS 端直接访问后端局域网地址。

## 9. 测试

后端启动后运行：

```powershell
cd backend
python test_api.py
python test_admin_flow.py
```

重点检查：

- 管理员与处置员登录
- 图片上传和检测落库
- 双检分流
- 自动派单和人工审核
- 工单接单、维修回传、模型复检、人工复检
- 摄像头和设备状态
- 知识库上传、检索和引用
- 统计接口
- 无令牌和非授权角色拦截

## 10. 常见问题

| 问题 | 检查内容 |
|---|---|
| 登录失败 | MySQL 是否启动、数据库是否初始化、后端 8081 是否运行 |
| 检测接口报模型未加载 | 8300 是否运行，访问 `/health` 查看 `ready` 和 `error` |
| 模型提示 Git LFS 指针 | 在仓库根目录执行 `git lfs install` 和 `git lfs pull` |
| AI 复核为空或失败 | `VISION_API_KEY` 是否配置、网络是否能访问 DashScope |
| Web 登录后接口 502 | Vite 的 `BACKEND` 地址是否指向正确的 8081 |
| 鸿蒙端请求失败 | `ApiClient.ets` 的地址是否为电脑局域网 IP，防火墙是否放行 8081 |
| 模拟摄像头没有页面 | 双击 `StartCameraSim.bat`，检查 8899 端口是否被占用 |
| 模拟摄像头选图后不能推流 | 页面后端地址应为 `http://localhost:8081`，AI 服务应为 8300 |
| 检测记录图片打不开 | 检查 `backend\uploads` 是否被移动或删除 |
| 真实摄像头连接失败 | 检查 RTSP 地址、账号密码、8400 网关和后端 `CAMERA_INGEST_SELF_URL` |
| HAP 无法安装到真机 | 在 DevEco Studio 配置签名；模拟器可使用调试运行 |
| 端口被占用 | 结束占用进程，或修改对应端口并同步更新配置 |

### 清空演示数据

不要直接删除 `backend\uploads`。如需清空检测和工单数据，应先备份数据库与图片，再由项目负责人执行数据库清理脚本。

## 11. 上传到 GitHub

仓库已经用 `.gitattributes` 将模型权重交给 Git LFS。第一次上传前确认：

```powershell
git lfs install
git lfs track
git check-attr filter models/damage/best_m512.pt models/damage/best_n.pt
```

`git check-attr filter` 对两个模型都应输出 `filter: lfs`。随后提交并推送：

```powershell
git add .
git status --short
git commit -m "整理开源仓库并加入模型权重"
git remote add github <你的 GitHub 仓库地址>
git push -u github main
```

如果已经存在名为 `github` 的远端，将 `git remote add` 改成 `git remote set-url github <你的 GitHub 仓库地址>`。

上传前重点检查：

- `backend/src/main/resources/application.yml` 中的 `VISION_API_KEY` 必须保持为空占位。
- 不要把 `.env`、真实 Key、数据库密码、`backend/uploads` 或运行日志加入提交。
- 两个 `.pt` 文件由 Git LFS 保存；GitHub 网页应显示为 LFS 文件，而不是普通二进制文件。
- GitHub 网页的 “Download ZIP” 可能只包含 LFS 指针。需要直接运行时请使用 `git clone`，或克隆后执行 `git lfs pull`。

如果已经误把真实 Key 提交，删除文件并不够，必须立即在云服务控制台吊销 Key，再清理 Git 历史。

## 12. 数据与模型许可

RDD2022 数据集按原数据集许可仅用于学术研究和比赛。Ultralytics YOLO 权重遵循 AGPL-3.0，分发衍生模型前应确认比赛和开源合规要求。模型的具体说明与校验信息见 `models/damage/README.md`。

生产部署时请设置独立的 `JWT_SECRET`、`DB_PASSWORD`、`CAMERA_CREDENTIAL_KEY` 和 `VISION_API_KEY`。演示账号和默认密码只用于本地开发，公开部署前必须修改。

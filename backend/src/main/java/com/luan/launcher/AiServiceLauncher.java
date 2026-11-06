package com.luan.launcher;

import jakarta.annotation.PreDestroy;
import java.io.File;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;

/**
 * 路安智巡 —— AI 推理服务随后端自动拉起组件
 * -------------------------------------------------
 * 当后端以 AI_MODE=real 启动时，自动拉起 ai-service(FastAPI) 子进程，
 * 使"前端→后端→推理"链路在只点一次后端 Run 的情况下即可打通。
 *
 * 生命周期策略：
 *  - 启动阶段：先关闭"本启动之前拉起的 ai-service 实例"(PID 文件精准定位)，
 *    再探活 8300；若仍有实例在跑(说明是用户手动起的)，则复用、不重复拉；
 *    否则拉起全新实例。这样保证 conf/env 等配置改动在重启后端后必然生效。
 *  - 关闭阶段：仅终止"我们自己拉起的"实例(PID 文件记录)，绝不误杀用户手动起的。
 */
@Component
public class AiServiceLauncher implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(AiServiceLauncher.class);

    @Value("${luan.ai.mode:real}")
    private String aiMode;

    @Value("${luan.ai.python-exe:python}")
    private String pythonExe;

    @Value("${luan.ai.service-dir:../ai-service}")
    private String serviceDir;

    @Value("${luan.ai.port:8300}")
    private int aiPort;

    @Value("${luan.ai.use-cuda:1}")
    private String useCuda;

    /** 仅当我们自己拉起的进程才记录，关闭时只杀它 */
    private Process aiProcess;

    /**
     * 相对路径按 JVM 工作目录解析；再向父目录查找 ai-service，
     * 兼容“从 backend 启动”和“从仓库根目录启动 JAR”两种方式。
     */
    private File resolveServiceDir() {
        File configured = new File(serviceDir);
        if (!configured.isAbsolute()) {
            configured = new File(System.getProperty("user.dir"), serviceDir);
        }
        if (isServiceDir(configured)) {
            return configured;
        }
        File cursor = new File(System.getProperty("user.dir")).getAbsoluteFile();
        for (int i = 0; i < 4 && cursor != null; i++, cursor = cursor.getParentFile()) {
            File candidate = new File(cursor, "ai-service");
            if (isServiceDir(candidate)) {
                return candidate;
            }
        }
        return configured;
    }

    private boolean isServiceDir(File dir) {
        return new File(dir, "main.py").isFile();
    }

    /** 记录本启动拉起的 ai-service PID，用于重启/关闭时精准 kill，绝不误杀用户手动起的实例 */
    private Path pidFile() {
        return new File(resolveServiceDir(), ".ai_launched_pid").toPath();
    }

    @Override
    public void run(ApplicationArguments args) {
        if (!"real".equalsIgnoreCase(aiMode)) {
            log.info("[ai-service] AI_MODE={} 非 real, 不自动拉起推理服务(sim 模式由后端直接返回模拟结果)", aiMode);
            return;
        }
        // 1) 关闭自己之前拉起的实例(保证 conf/env 改动在重启后端后生效)
        killOwnInstance();
        // 2) 若 8300 仍有实例在跑(用户手动起的), 直接复用, 不重复拉
        if (isHealthy()) {
            log.info("[ai-service] 端口 {} 已有实例在运行(非本启动拉起), 直接复用, 不重复拉起", aiPort);
            return;
        }
        // 3) 否则拉起新实例并写 PID
        try {
            startService();
        } catch (Exception e) {
            log.error("[ai-service] 自动拉起失败, 请手动启动: cd {} && {} main.py | 原因: {}",
                    resolveServiceDir(), pythonExe, e.getMessage());
        }
    }

    /** 关闭本启动之前通过 PID 文件记录的 ai-service 实例 */
    private void killOwnInstance() {
        try {
            Path f = pidFile();
            if (!Files.exists(f)) {
                return;
            }
            String s = Files.readString(f).trim();
            if (s.isEmpty()) {
                return;
            }
            long pid = Long.parseLong(s);
            ProcessHandle.of(pid).ifPresent(h -> {
                if (!h.isAlive()) {
                    return;
                }
                // 防 PID 复用误杀：强制杀死后端时 @PreDestroy 不执行，PID 文件可能残留；
                // 若该 PID 已被系统分配给别的进程，直接 destroy 会误伤。
                String cmd = h.info().commandLine().orElse("");
                if (!cmd.contains("main.py")) {
                    log.warn("[ai-service] PID={} 已不是 ai-service(实际进程: {}), 疑似 PID 复用, 跳过终止",
                            pid, cmd.length() > 80 ? cmd.substring(0, 80) : cmd);
                    return;
                }
                log.info("[ai-service] 关闭之前本启动拉起的实例 PID={}", pid);
                h.destroy();
                try {
                    Thread.sleep(2000);
                } catch (InterruptedException ignored) {
                    Thread.currentThread().interrupt();
                }
                if (h.isAlive()) {
                    h.destroyForcibly();
                }
            });
        } catch (Exception e) {
            log.warn("[ai-service] killOwnInstance 异常: {}", e.getMessage());
        }
    }

    private boolean isHealthy() {
        try {
            HttpClient client = HttpClient.newBuilder()
                    .connectTimeout(Duration.ofSeconds(1)).build();
            HttpRequest req = HttpRequest.newBuilder()
                    .uri(URI.create("http://localhost:" + aiPort + "/health"))
                    .timeout(Duration.ofSeconds(1)).GET().build();
            HttpResponse<String> resp = client.send(req, HttpResponse.BodyHandlers.ofString());
            return resp.statusCode() == 200;
        } catch (Exception e) {
            return false;
        }
    }

    /**
     * 解析本次 ai-service 的日志文件。
     *
     * <p><b>为什么不能用固定文件名：</b>Windows 对已打开的文件加独占写锁。若上一次的 python 实例
     * 没退干净(Force kill 时 @PreDestroy 不执行, 句柄泄漏)，ProcessBuilder 重定向到同名
     * ai_service.log 会直接抛 "拒绝访问"，导致推理服务根本起不来 —— 这正是之前
     * 「后端起来但 8300 连不上」的真实原因。故按「固定名 → 带时间戳 → 丢弃输出」三级降级，
     * 保证<b>日志文件写不出来也必须把服务拉起来</b>。</p>
     */
    private ProcessBuilder.Redirect resolveLog(File dir) {
        String ts = LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMdd_HHmmss"));
        String banner = "\n===== ai-service 启动 " + LocalDateTime.now() + " =====\n";
        for (File cand : new File[]{
                new File(dir, "ai_service.log"),
                new File(dir, "ai_service_" + ts + ".log")}) {
            try (FileOutputStream out = new FileOutputStream(cand, true)) {
                out.write(banner.getBytes(StandardCharsets.UTF_8));
                if (cand.getName().contains("_")) {
                    log.info("[ai-service] 标准日志文件被占用, 改用 {}", cand.getName());
                }
                return ProcessBuilder.Redirect.appendTo(cand);
            } catch (Exception e) {
                // 被其它进程独占, 试下一个候选
            }
        }
        log.warn("[ai-service] 日志文件均不可写(被占用), 本次推理服务输出被丢弃; 服务仍会启动");
        return ProcessBuilder.Redirect.DISCARD;
    }

    private void startService() throws Exception {
        File dir = resolveServiceDir();
        if (!dir.isDirectory()) {
            throw new FileNotFoundException("ai-service 目录不存在: " + dir.getAbsolutePath());
        }
        ProcessBuilder pb = new ProcessBuilder(
                        pythonExe, "main.py")
                .directory(dir)
                .redirectOutput(resolveLog(dir))
                .redirectErrorStream(true);
        pb.environment().put("USE_CUDA", useCuda);
        pb.environment().put("PORT", String.valueOf(aiPort));
        aiProcess = pb.start();
        long pid = aiProcess.pid();
        // 记录 PID, 便于后续精准关闭(不误杀用户手动起的)
        try {
            Files.writeString(pidFile(), String.valueOf(pid));
        } catch (Exception ignored) {
        }
        log.info("[ai-service] 已随后端自动拉起, PID={}", pid);
        waitUntilReady(pid);
    }

    /**
     * 后台等待推理服务就绪并打点，避免用户以为"后端起来了但还是连不上 8300"。
     * YOLO 权重载入显存约需 15~50s，这里只观测不阻塞 Spring 启动。
     */
    private void waitUntilReady(long pid) {
        Thread t = new Thread(() -> {
            long t0 = System.currentTimeMillis();
            long timeoutMs = 180_000L;
            while (System.currentTimeMillis() - t0 < timeoutMs) {
                if (isHealthy()) {
                    log.info("[ai-service] 推理服务已就绪 (PID={}, 耗时 {} ms)", pid,
                            System.currentTimeMillis() - t0);
                    return;
                }
                try {
                    Thread.sleep(1000);
                } catch (InterruptedException ie) {
                    Thread.currentThread().interrupt();
                    return;
                }
            }
            log.error("[ai-service] {} 秒内推理服务仍未就绪, 请检查日志 {}\\ai_service*.log",
                    timeoutMs / 1000, resolveServiceDir());
        }, "ai-service-ready-waiter");
        t.setDaemon(true);
        t.start();
    }

    /** ── 自愈：推理服务挂掉后由下一帧自动恢复 ───────────────────────── */

    private volatile long lastRetryAt = 0L;
    private static final long RETRY_COOLDOWN_MS = 30_000L;

    /**
     * 每次真实推理前调用：若 8300 不通则尝试重新拉起（带 30s 冷却，避免每一帧都重启）。
     * 演示途中 python 崩溃 / 显存 OOM 退出时，无需人工干预即可继续推流。
     */
    public void ensureAlive() {
        if (!"real".equalsIgnoreCase(aiMode) || aiMode == null) return;
        if (isHealthy()) return;
        long now = System.currentTimeMillis();
        if (now - lastRetryAt < RETRY_COOLDOWN_MS) return;
        lastRetryAt = now;
        log.warn("[ai-service] 推理服务({}) 无响应, 尝试自愈重启...", aiPort);
        try {
            if (aiProcess != null && aiProcess.isAlive()) {
                aiProcess.destroyForcibly();
                aiProcess.waitFor();
            }
        } catch (Exception ignored) {
            // 进程已退出，忽略
        }
        try {
            startService();
        } catch (Exception e) {
            log.error("[ai-service] 自愈重启失败: {}", e.getMessage());
        }
    }

    @PreDestroy
    public void destroy() {
        try {
            Files.deleteIfExists(pidFile());
        } catch (Exception ignored) {
        }
        if (aiProcess != null && aiProcess.isAlive()) {
            log.info("[ai-service] 随后端关闭, 终止推理服务 PID={}", aiProcess.pid());
            aiProcess.destroy();
            try {
                Thread.sleep(3000);
            } catch (InterruptedException ignored) {
                Thread.currentThread().interrupt();
            }
            if (aiProcess.isAlive()) {
                aiProcess.destroyForcibly();
            }
        }
    }
}

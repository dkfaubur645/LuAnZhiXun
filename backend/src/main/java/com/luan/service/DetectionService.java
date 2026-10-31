package com.luan.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.luan.common.BizException;
import com.luan.dto.AiReviewDTO;
import com.luan.dto.DetectItemDTO;
import com.luan.dto.DetectResponseDTO;
import com.luan.entity.Camera;
import com.luan.entity.DetectionDetail;
import com.luan.entity.DetectionRecord;
import com.luan.mapper.CameraMapper;
import com.luan.mapper.DetectionDetailMapper;
import com.luan.mapper.DetectionRecordMapper;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.*;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.client.RestTemplate;
import org.springframework.web.multipart.MultipartFile;

import jakarta.annotation.PreDestroy;
import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.LocalDateTime;
import java.util.*;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

@Service
public class DetectionService {

    private static final Logger log = LoggerFactory.getLogger(DetectionService.class);

    private final DetectionRecordMapper recordMapper;
    private final DetectionDetailMapper detailMapper;
    private final CameraMapper cameraMapper;
    private final ObjectMapper objectMapper;
    private final IssueService issueService;
    private final AiReviewService aiReviewService;
    /** AI 推理服务的生命周期管理：自动拉起 / 自愈重启 */
    private final com.luan.launcher.AiServiceLauncher aiServiceLauncher;

    /**
     * 大模型复核线程池：视觉复核单帧耗时数十秒，必须与主请求解耦。
     * 队列有界 + 丢弃最旧策略，防止推流高峰把任务堆积到内存溢出。
     */
    private final ExecutorService reviewExecutor;
    private final AtomicInteger threadSeq = new AtomicInteger();

    @Value("${luan.upload-dir}")
    private String uploadDir;

    @Value("${luan.ai.mode}")
    private String aiMode;

    /**
     * 空帧（YOLO 零检出）是否也送视觉大模型独立查图。
     * 这是双检的另一半：YOLO 漏检的病害，只有"看得到图"的模型才能兜底发现。
     * 每帧约多花几秒与几百 token，演示价值大，默认开启。
     */
    @Value("${luan.ai.review-empty-frame:true}")
    private boolean reviewEmptyFrame;

    @Value("${luan.ai.base-url}")
    private String aiBaseUrl;

    @Value("${luan.ai.connect-timeout-ms}")
    private int connectTimeout;

    @Value("${luan.ai.read-timeout-ms}")
    private int readTimeout;

    private static final Set<String> ALLOWED = Set.of("jpg", "jpeg", "png");

    @Transactional
    public DetectionRecord create(Long userId, MultipartFile file, Long cameraId) throws Exception {
        String ext = Optional.ofNullable(file.getOriginalFilename())
                .filter(f -> f.contains("."))
                .map(f -> f.substring(f.lastIndexOf('.') + 1).toLowerCase()).orElse("");
        if (!ALLOWED.contains(ext)) throw new BizException("仅支持 jpg/jpeg/png 图片");
        if (file.isEmpty() || file.getSize() > 10 * 1024 * 1024) throw new BizException("图片大小需在 10MB 以内");

        Path dir = Paths.get(uploadDir).toAbsolutePath();
        Files.createDirectories(dir);
        String filename = UUID.randomUUID() + "." + ext;
        file.transferTo(dir.resolve(filename).toFile());

        DetectionRecord rec = new DetectionRecord();
        rec.setUserId(userId);
        rec.setCameraId(cameraId);
        rec.setImageUrl("/uploads/" + filename);
        rec.setTaskType("damage");
        rec.setCreateTime(LocalDateTime.now());

        // 摄像头推流: 标记设备在线并累计上传次数
        if (cameraId != null) {
            Camera cam = cameraMapper.selectById(cameraId);
            if (cam != null) {
                cam.setStatus("online");
                cam.setLastUploadTime(LocalDateTime.now());
                cam.setTotalUploads(cam.getTotalUploads() == null ? 1L : cam.getTotalUploads() + 1);
                cameraMapper.updateById(cam);
            }
        }

        DetectResponseDTO ai;
        try {
            // 推理服务若中途崩溃，此处自动重新拉起(内部有 30s 冷却)，演示途中无需人工干预
            aiServiceLauncher.ensureAlive();
            ai = "real".equals(aiMode) ? callRealAi(dir.resolve(filename)) : mockAi();
        } catch (Exception e) {
            log.error("AI 推理失败", e);
            rec.setStatus("failed");
            rec.setModelName("real".equals(aiMode) ? "ai-service" : "SIM-MOCK");
            recordMapper.insert(rec);
            throw new BizException("AI 推理失败: " + e.getMessage());
        }

        rec.setStatus("done");
        rec.setModelName(ai.getModel());
        rec.setModelVersion(ai.getVersion());
        rec.setRequestId(ai.getRequestId());
        rec.setSimulated(Boolean.TRUE.equals(ai.getSimulated()));

        BufferedImage img = ImageIO.read(dir.resolve(filename).toFile());
        List<DetectionDetail> details = new ArrayList<>();
        for (DetectItemDTO it : ai.getResults()) {
            DetectionDetail d = new DetectionDetail();
            d.setClassName(it.getClassName());
            d.setClassIndex(it.getClassIndex());
            d.setConfidence(it.getConfidence());
            d.setBoxX1(it.getX1()); d.setBoxY1(it.getY1());
            d.setBoxX2(it.getX2()); d.setBoxY2(it.getY2());
            d.setImageWidth(it.getWidth() != null ? it.getWidth() : (img != null ? img.getWidth() : null));
            d.setImageHeight(it.getHeight() != null ? it.getHeight() : (img != null ? img.getHeight() : null));
            details.add(d);
        }
        String[] risk = RiskRule.evaluate(details);
        rec.setRiskLevel(risk[0]);

        // 第一检的框坐标与规则定级先落库，保证接口立刻返回、推流不阻塞
        recordMapper.insert(rec);
        for (DetectionDetail d : details) { d.setRecordId(rec.getId()); detailMapper.insert(d); }

        // 先完成 AI 复核，只有 AI 最终确认存在病害时才由 syncAiReview 创建问题。
        // YOLO 检出但 AI 判误报/存疑时只保留检测记录，不进入风险审核。

        // ===== 双检第二检：大模型复核（异步）=====
        // 视觉大模型要把整帧图像编码成 token，实测单帧 30~60s，同步等待会让摄像头推流卡死。
        // 因此这里在事务提交后再丢到后台线程池，复核结果写回本条记录并同步到关联问题。
        int rw = (img != null ? img.getWidth() : 0);
        int rh = (img != null ? img.getHeight() : 0);
        scheduleReview(rec, details, rw, rh, img);

        return rec;
    }

    /**
     * 事务提交后触发大模型复核。
     *
     * <p>用 afterCommit 而不是直接提交任务：记录尚未提交时异步线程可能读不到，
     * 且主事务回滚后不该再留下一条"已复核"的数据。</p>
     */
    private void scheduleReview(DetectionRecord rec, List<DetectionDetail> details,
                                int w, int h, BufferedImage img) {
        if (img == null) return;
        // 空帧（零检出）默认也送检：让视觉模型独立查图，兜住 YOLO 的漏检
        if ((details == null || details.isEmpty()) && !reviewEmptyFrame) return;
        byte[] frame;
        try {
            frame = AiReviewService.toJpeg(img, 512);
        } catch (Exception e) {
            log.warn("巡检帧压缩失败，跳过本帧复核: {}", e.toString());
            return;
        }
        Long recordId = rec.getId();
        Runnable task = () -> doReview(recordId, details, w, h, frame);
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    submitReview(task);
                }
            });
        } else {
            submitReview(task);
        }
    }

    /** 提交复核任务；队列满时丢弃最旧的任务，宁可少一次复核也不拖垮接口 */
    private void submitReview(Runnable task) {
        try {
            reviewExecutor.submit(task);
        } catch (Exception e) {
            log.warn("复核任务提交失败: {}", e.toString());
        }
    }

    /** 执行复核并回写记录 + 同步到关联问题 */
    private void doReview(Long recordId, List<DetectionDetail> details,
                          int w, int h, byte[] frame) {
        try {
            AiReviewDTO rv = aiReviewService.review(details, w, h, frame);
            DetectionRecord upd = new DetectionRecord();
            upd.setId(recordId);
            upd.setAiVerdict(rv.getVerdict());
            upd.setAiRiskLevel(rv.getRiskLevel());
            upd.setAiReason(rv.getReason());
            upd.setAiSuggestion(rv.getSuggestion());
            upd.setAiCitations(rv.getCitations() == null || rv.getCitations().isEmpty()
                    ? null : String.join(" | ", rv.getCitations()));
            upd.setAiModel(rv.getModel());
            upd.setAiLatencyMs(rv.getLatencyMs());
            upd.setAiSource(rv.getSource());
            upd.setAiVisualDesc(rv.getVisualDesc());
            recordMapper.updateById(upd);
            issueService.syncAiReview(recordId, details, rv);
            log.info(">>> 大模型复核完成 recordId={} source={} model={} {}ms",
                    recordId, rv.getSource(), rv.getModel(), rv.getLatencyMs());
        } catch (Exception e) {
            log.warn("大模型复核失败（记录已入库，不影响主流程）: {}", e.toString());
        }
    }

    /**
     * 对外暴露的推理入口: 供工单复核复用同一套模型(真实/模拟由 luan.ai.mode 决定)。
     * @param imageFile 已落盘的图片
     */
    public DetectResponseDTO detectImageFile(Path imageFile) throws Exception {
        return "real".equals(aiMode) ? callRealAi(imageFile) : mockAi();
    }

    /** 真实 AI 服务: POST {base}/detect {"image_base64":...} */
    private DetectResponseDTO callRealAi(Path imageFile) throws Exception {
        SimpleClientHttpRequestFactory f = new SimpleClientHttpRequestFactory();
        f.setConnectTimeout(connectTimeout);
        f.setReadTimeout(readTimeout);
        RestTemplate rt = new RestTemplate(f);

        Map<String, Object> body = new HashMap<>();
        body.put("image_base64", Base64.getEncoder().encodeToString(Files.readAllBytes(imageFile)));
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        ResponseEntity<DetectResponseDTO> resp =
                rt.postForEntity(aiBaseUrl + "/detect", new HttpEntity<>(body, headers), DetectResponseDTO.class);
        if (!resp.getStatusCode().is2xxSuccessful() || resp.getBody() == null)
            throw new IllegalStateException("AI服务响应异常 " + resp.getStatusCode());
        return resp.getBody();
    }

    /** 模拟推理 —— 明确标记 SIM-MOCK, 未接入真实模型前仅供联调演示 */
    private DetectResponseDTO mockAi() {
        DetectResponseDTO r = new DetectResponseDTO();
        r.setRequestId(UUID.randomUUID().toString());
        r.setModel("SIM-MOCK");
        r.setVersion("v0-demo");
        r.setSimulated(true);
        List<DetectItemDTO> items = new ArrayList<>();
        items.add(item("D40", 3, 0.87, 180, 220, 320, 380, 600, 600));
        items.add(item("D20", 2, 0.62, 350, 120, 540, 300, 600, 600));
        r.setResults(items);
        return r;
    }

    private DetectItemDTO item(String cls, int idx, double conf, int x1, int y1, int x2, int y2, int w, int h) {
        DetectItemDTO it = new DetectItemDTO();
        it.setClassName(cls); it.setClassIndex(idx); it.setConfidence(conf);
        it.setX1(x1); it.setY1(y1); it.setX2(x2); it.setY2(y2);
        it.setWidth(w); it.setHeight(h);
        return it;
    }

    /** 分页列表: 当前仅有道路病害检测。 */
    public Page<DetectionRecord> page(Long userId, String role, long page, long size) {
        Page<DetectionRecord> p = new Page<>(page, size);
        com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<DetectionRecord> qw =
                new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<>();
        if (!"admin".equals(role)) qw.eq("user_id", userId);
        qw.orderByDesc("create_time");
        Page<DetectionRecord> pg = recordMapper.selectPage(p, qw);
        // 批量填充本帧检出数：前端据此区分「零检出帧的 reject=双检一致无异常」
        // 与「有检出帧的 reject=AI 拦下误报」，两种 reject 的展示语义完全不同。
        if (!pg.getRecords().isEmpty()) {
            List<Long> ids = pg.getRecords().stream().map(DetectionRecord::getId).toList();
            Map<Long, Long> cnt = detailMapper.selectList(
                            new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<DetectionDetail>()
                                    .in("record_id", ids))
                    .stream().collect(java.util.stream.Collectors.groupingBy(
                            DetectionDetail::getRecordId, java.util.stream.Collectors.counting()));
            for (DetectionRecord r : pg.getRecords()) {
                r.setDetailCount(cnt.getOrDefault(r.getId(), 0L).intValue());
            }
        }
        return pg;
    }

    public Map<String, Object> get(Long userId, String role, Long id) {
        DetectionRecord rec = recordMapper.selectById(id);
        if (rec == null) throw new BizException("记录不存在");
        if (!"admin".equals(role) && !rec.getUserId().equals(userId)) throw new BizException(403, "无权查看");
        List<DetectionDetail> details = detailMapper.selectList(
                new com.baomidou.mybatisplus.core.conditions.query.QueryWrapper<DetectionDetail>()
                        .eq("record_id", id));
        Map<String, Object> m = new HashMap<>();
        m.put("record", rec);
        m.put("details", details);
        return m;
    }

    public DetectionService(DetectionRecordMapper recordMapper, DetectionDetailMapper detailMapper, CameraMapper cameraMapper, ObjectMapper objectMapper, IssueService issueService, AiReviewService aiReviewService, com.luan.launcher.AiServiceLauncher aiServiceLauncher) {
        this.recordMapper = recordMapper;
        this.detailMapper = detailMapper;
        this.cameraMapper = cameraMapper;
        this.objectMapper = objectMapper;
        this.issueService = issueService;
        this.aiReviewService = aiReviewService;
        this.aiServiceLauncher = aiServiceLauncher;
        // 6 路并发：高帧率巡检推流时视觉复核可能耗时较长，避免队列堆积。
        this.reviewExecutor = new ThreadPoolExecutor(0, 6, 60L, TimeUnit.SECONDS,
                new LinkedBlockingQueue<>(64),
                r -> {
                    Thread t = new Thread(r, "ai-review-" + threadSeq.incrementAndGet());
                    t.setDaemon(true);
                    return t;
                },
                new ThreadPoolExecutor.DiscardOldestPolicy());
    }

    /** 应用关闭时释放复核线程池 */
    @PreDestroy
    public void shutdownReviewExecutor() {
        reviewExecutor.shutdownNow();
    }
}

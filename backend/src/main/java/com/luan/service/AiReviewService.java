package com.luan.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.luan.dto.AiReviewDTO;
import com.luan.entity.DetectionDetail;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.SystemMessage;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.ai.chat.prompt.Prompt;
import org.springframework.ai.content.Media;
import org.springframework.ai.openai.OpenAiChatModel;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.MimeTypeUtils;

import javax.imageio.ImageIO;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 大模型复核研判服务（双检架构的「语义层」）
 *
 * <p>分工：<br>
 * · 第一检 · 视觉模型(YOLO，Python ai-service)：负责「目标在哪、属于哪一类」，快但只有固定类别、存在误检；<br>
 * · 第二检 · 大模型(本服务)：负责「真的吗、多严重、怎么办」，结合 RAG 规范条文给出可溯源的研判与处置建议。</p>
 *
 * <p>第二检使用 Spring AI 官方 OpenAI 通道，指向阿里云百炼 DashScope 的
 *   <b>qwen3.8-flash</b>（原生视觉语言模型，支持图像输入；实测比 qwen3.8-max 快 2~3 倍），
 *   把巡检帧图像 base64 编码后<b>连同检测文本一起送入视觉大模型</b>——大模型真正"看到"图像，
 *   并回传它自己理解的画面内容（visualDesc），与 YOLO 结论交叉验证。</p>
 *
 * <p>工程约定：<br>
 * 1. 绝不阻塞主流程 —— 未配置 / 超时 / 异常 / 解析失败一律返回 source=fallback 的降级结论，
 *    检测记录照常入库；<br>
 * 2. 有检出时用于防误报；空帧也可用于独立查图、防漏报；<br>
 * 3. 结论只作辅助，风险等级以规则引擎 RiskRule 为准，两者不一致时由前端标注「双检分歧」交人工复核。</p>
 */
@Service
public class AiReviewService {

    private static final Logger log = LoggerFactory.getLogger(AiReviewService.class);

    private static final Pattern JSON_BLOCK = Pattern.compile("\\{[\\s\\S]*}");
    private static final Set<String> VALID_VERDICT = Set.of("confirm", "reject", "uncertain");
    private static final Set<String> VALID_RISK = Set.of("low", "medium", "critical");

    /** 空帧（视觉模型无检出）时的固定降级文案，fallback 需据此区分措辞 */
    private static final String EMPTY_FRAME = "本帧无检出目标，未调用大模型";

    /** 视觉系统提示词：模型会真实收到图像，要求交叉验证。
     *  措辞刻意精简 —— 实测显示输出 token 数是视觉复核延迟的第一大因素，
     *  多余的客套话只会让每一帧多等十几秒。 */
    private static final String SYSTEM_PROMPT = """
            资深道路养护工程师。逐框查看原图，与 YOLO 结果交叉验证。
            区分“目标是否存在”和“类别是否准确”，类别偏差不等于目标不存在。
            任一个框内存在真实病害即 confirm，其他误检框不影响整体确认。
            仅当所有 YOLO 框都明确对应标线、井盖、水渍等非病害，且画面中无真实病害时才 reject。
            道路边线、标线、路缘石、道路接缝、阴影、轮胎印、水渍和普通纹理不属于病害。
            只有线状阴影或颜色变化、没有裂缝边缘、剥落或破损纹理时，不得 confirm。
            已完成灌缝或灌封的既有裂缝，若填充饱满、边缘粘结良好、无脱落、无沉陷、
            无扩展开裂，应视为已处置完成，不属于当前病害，不得 confirm。
            若密封胶老化脱落、出现新裂缝、边缘碎裂或明显沉陷，则仍属于病害。
            遮挡、模糊、尺度不足或无法确定时使用 uncertain，不得默认判误报。
            没有标尺或参照物时，禁止用 3mm 等绝对尺寸否定病害。
            风险等级为 low 时不要声称发现需要人工处置的新病害。
            只输出 JSON，不含解释。
            """;

    private final KnowledgeRetriever retriever;
    private final ObjectMapper objectMapper;
    /** 走 OpenAI 兼容协议的视觉大模型（阿里云百炼）。 */
    private final ObjectProvider<OpenAiChatModel> visionProvider;
    private final boolean enabled;
    /** 是否启用视觉大模型复核。 */
    private final boolean visionEnabled;
    /** 视觉模型名称。 */
    private final String visionModel;

    public AiReviewService(KnowledgeRetriever retriever,
                           ObjectMapper objectMapper,
                           ObjectProvider<OpenAiChatModel> visionProvider,
                           @Value("${luan.ai.review-enabled:true}") boolean enabled,
                           @Value("${luan.ai.vision-enabled:true}") boolean visionEnabled,
                           @Value("${spring.ai.openai.chat.options.model:qwen3.8-flash}") String visionModel) {
        this.retriever = retriever;
        this.objectMapper = objectMapper;
        this.visionProvider = visionProvider;
        this.enabled = enabled;
        this.visionEnabled = visionEnabled;
        this.visionModel = (visionModel == null || visionModel.isBlank()) ? "qwen3.8-flash" : visionModel;
    }

    /**
     * 对视觉模型检出结果做大模型复核，<b>并附上一帧原始图像供视觉大模型查看</b>
     *
     * @param details  视觉模型检出明细
     * @param imgW     原图宽
     * @param imgH     原图高
     * @param frame    原始巡检帧；视觉大模型将直接读取该图像
     * @return 研判结论；任何异常都降级返回，绝不抛出
     */
    public AiReviewDTO review(List<DetectionDetail> details, Integer imgW, Integer imgH, byte[] frame) {
        if (!enabled) return fallback("大模型复核已关闭", null);
        boolean empty = (details == null || details.isEmpty());
        if (!visionEnabled) return fallback("视觉大模型复核已关闭", null);
        if (frame == null || frame.length == 0) {
            if (empty) return fallback(EMPTY_FRAME, null);
            return fallback("未提供巡检帧，无法执行视觉复核", null);
        }

        int w = (imgW != null && imgW > 0) ? imgW : 0;
        int h = (imgH != null && imgH > 0) ? imgH : 0;

        List<String> lines = new ArrayList<>();
        Set<String> classes = new LinkedHashSet<>();
        for (int i = 0; i < details.size(); i++) {
            DetectionDetail d = details.get(i);
            String cls = d.getClassName() == null ? "-" : d.getClassName();
            classes.add(cls);
            double conf = d.getConfidence() == null ? 0 : d.getConfidence();
            int bw = Math.max(0, nz(d.getBoxX2()) - nz(d.getBoxX1()));
            int bh = Math.max(0, nz(d.getBoxY2()) - nz(d.getBoxY1()));
            double area = (w > 0 && h > 0) ? (bw * bh * 100.0 / (w * h)) : 0;
            double cx = nz(d.getBoxX1()) + bw / 2.0;
            double cy = nz(d.getBoxY1()) + bh / 2.0;
            double ratio = bh > 0 ? (double) bw / bh : 0;
            lines.add(String.format(Locale.CHINA,
                    "%d. %s(%s) 置信度 %.2f 框尺寸 %dx%d 占画面 %.2f%% 位于 %s 长宽比 %.2f",
                    i + 1, KnowledgeRetriever.classCn(cls), cls, conf, bw, bh, area,
                    position(cx, cy, w, h), ratio));
        }

        List<KnowledgeRetriever.Chunk> chunks = retriever.retrieve(classes, 3);
        StringBuilder kb = new StringBuilder();
        List<String> cites = new ArrayList<>();
        if (chunks.isEmpty()) {
            kb.append("（知识库未命中相关条文）");
        } else {
            for (KnowledgeRetriever.Chunk c : chunks) {
                kb.append("- ").append(c.citation()).append("：").append(c.text).append("\n\n");
                cites.add(c.citation());
            }
        }

        // ===== 视觉大模型复核：原始巡检帧直接随消息发送 =====
        OpenAiChatModel vl = visionProvider.getIfAvailable();
        if (vl == null) {
            log.warn("视觉模型客户端未初始化（检查 spring.ai.openai.api-key / base-url）");
            return fallback("视觉大模型客户端未初始化", null);
        }
        try {
            return callVision(vl, w, h, details, lines, kb.toString(), cites, frame);
        } catch (Exception e) {
            log.warn("视觉大模型复核失败: {}", e.toString());
            return fallback("视觉大模型复核失败（" + e.getClass().getSimpleName() + "）", null);
        }
    }

    /**
     * 视觉大模型复核。
     *
     * <p>这里会把巡检帧压缩成 JPEG 后以 base64 data URI
     * 的形式<b>随消息体一起上传</b>，视觉大模型是真的"看到"了这帧图像，
     * 再与 YOLO 的检出框交叉验证。返回的 visualDesc 是模型对画面的自述，
     * 可作为"模型确实读取了图像"的直接证据。</p>
     */
    private AiReviewDTO callVision(OpenAiChatModel vl, int w, int h,
                                   List<DetectionDetail> details, List<String> lines,
                                   String kb, List<String> cites, byte[] frame) throws Exception {
        String taskCn = "路面病害检测";
        String prompt;
        if (details == null || details.isEmpty()) {
            // 空帧复核 —— 双检的另一半：YOLO 说"没问题"，让视觉模型独立查图兜住漏检
            String target = "裂缝、坑槽、龟裂等病害";
            prompt = String.format(Locale.CHINA, """
                    %s。图随附。YOLO 本帧未检出任何目标。
                    请你独立查看图像，判断是否存在被漏检的%s。
                    判定：清晰可见的真实病害才 confirm；只有路面明确干净时才 reject；
                    看不清、被遮挡或受尺度限制时用 uncertain。无标尺时不要以毫米尺寸作为判据。
                    道路边线、路缘石、接缝、阴影、轮胎印仅属正常路面特征，不得据此 confirm。
                    必须同时看到裂缝边缘或破损纹理，且达到中风险以上，才可使用 confirm。
                    只是细线、色差、纹理变化或低风险瑕疵时必须使用 reject 或 uncertain。
                    已灌缝/灌封的裂缝，填充饱满、粘结良好、无脱落、无沉陷、无扩展开裂时，
                    属于已处置裂缝，不得判定为当前病害；仅在密封失效或再次破损时 confirm。
                    字数上限：visual_desc 20 字、reason 35 字、suggestion 25 字。
                    输出 JSON：
                    {"visual_desc":"看到的路面","verdict":"confirm|reject|uncertain","risk_level":"low|medium|critical","reason":"依据","suggestion":"处置建议"}
                    """, taskCn, target);
        } else {
            // 输出越短越快：实测长 prompt+500tok 约 91s，精简后 160tok 约 27s。
            // citations 不向模型索取，由后端用 RAG 检索结果直接填充，进一步压缩生成量。
            prompt = String.format(Locale.CHINA, """
                    %s。图随附。YOLO 检出 %d 处：
                    %s
                    规范：%s
                    逐框判定：任一处存在真实病害即 confirm；仅当所有框均明确为非病害且图中无真实病害时才 reject；
                    图像模糊、遮挡或无法判断时用 uncertain。类别不符不等于目标不存在；无标尺时不得用毫米尺寸否定病害。
                    已灌封裂缝若灌缝料饱满、边缘粘结良好、无脱落/沉陷/扩展开裂，视为已处置，不得 confirm；
                    灌缝料失效、脱落或裂缝重新扩展时才判为病害。
                    字数上限：visual_desc 20 字、reason 35 字、suggestion 25 字，超出会被截断。
                    输出 JSON：
                    {"visual_desc":"看到的路面","verdict":"confirm|reject|uncertain","risk_level":"low|medium|critical","reason":"依据","suggestion":"处置建议"}
                    """, taskCn, details.size(), String.join("\n", lines), kb);
        }

        long t0 = System.currentTimeMillis();
        Media media = Media.builder().mimeType(MimeTypeUtils.IMAGE_JPEG).data(frame).build();
        UserMessage userMessage = UserMessage.builder().text(prompt).media(List.of(media)).build();
        Prompt p = new Prompt(List.of(new SystemMessage(SYSTEM_PROMPT), userMessage));

        String content = ChatClient.builder(vl).build().prompt(p).call().content();
        return parse(content, cites, t0, "dashscope-vl", visionModel);
    }

    /**
     * 统一解析大模型返回内容，抽走/容错后再组装结论。
     *
     * @throws Exception 内容为空、无 JSON、JSON 非法 —— 交给上层降级处理
     */
    private AiReviewDTO parse(String content, List<String> kbCites, long t0,
                              String source, String modelName) throws Exception {
        if (content == null || content.isBlank()) throw new IllegalStateException("大模型返回为空");
        Matcher m = JSON_BLOCK.matcher(content);
        if (!m.find()) throw new IllegalStateException("大模型返回内容无 JSON");
        JsonNode o = objectMapper.readTree(m.group());

        String verdict = lower(o.path("verdict").asText(""));
        String risk = lower(o.path("risk_level").asText(""));
        if (!VALID_VERDICT.contains(verdict)) verdict = "uncertain";
        if (!VALID_RISK.contains(risk)) risk = null;

        List<String> cs = new ArrayList<>();
        JsonNode arr = o.path("citations");
        if (arr.isArray()) {
            for (JsonNode n : arr) {
                if (cs.size() >= 2) break;
                String s = n.asText("").trim();
                if (!s.isEmpty()) cs.add(clamp(s, 120));
            }
        }
        if (cs.isEmpty()) cs = kbCites.subList(0, Math.min(2, kbCites.size()));

        AiReviewDTO dto = new AiReviewDTO();
        dto.setVerdict(verdict);
        dto.setRiskLevel(risk);
        dto.setReason(clamp(o.path("reason").asText(""), 200));
        dto.setSuggestion(clamp(o.path("suggestion").asText(""), 200));
        dto.setCitations(cs);
        dto.setModel(modelName);
        dto.setLatencyMs((int) (System.currentTimeMillis() - t0));
        dto.setSource(source);
        dto.setVisualDesc(clamp(o.path("visual_desc").asText(""), 200));
        return dto;
    }

    /**
     * 便捷重载：直接传原始帧图像，内部压缩为 JPEG 后送视觉复核。
     */
    public AiReviewDTO review(List<DetectionDetail> details,
                              Integer imgW, Integer imgH, BufferedImage frame) {
        byte[] bytes = null;
        if (frame != null) {
            try {
                bytes = toJpeg(frame, 960);
            } catch (Exception e) {
                log.warn("巡检帧压缩失败，跳过本帧复核: {}", e.toString());
            }
        }
        return review(details, imgW, imgH, bytes);
    }

    /**
     * 缩放并编码为 JPEG。视觉 API 对单图体积有限制，巡检帧通常几 MB，需先压到千级 KB。
     */
    public static byte[] toJpeg(BufferedImage src, int maxSide) throws Exception {
        int w = src.getWidth(), h = src.getHeight();
        double scale = Math.min(1.0, (double) maxSide / Math.max(w, h));
        int tw = Math.max(1, (int) (w * scale));
        int th = Math.max(1, (int) (h * scale));
        BufferedImage out = new BufferedImage(tw, th, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = out.createGraphics();
        try {
            g.drawImage(src, 0, 0, tw, th, null);
        } finally {
            g.dispose();
        }
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        ImageIO.write(out, "jpg", bos);
        return bos.toByteArray();
    }

    private static int nz(Integer v) {
        return v == null ? 0 : v;
    }

    private static String lower(String s) {
        return s == null ? "" : s.trim().toLowerCase(Locale.ROOT);
    }

    private static String position(double cx, double cy, int w, int h) {
        if (w <= 0 || h <= 0) return "未知";
        String col = cx < w / 3.0 ? "左侧" : (cx > w * 2.0 / 3.0 ? "右侧" : "中部");
        String row = cy < h / 3.0 ? "上部" : (cy > h * 2.0 / 3.0 ? "下部" : "中部");
        return row + col;
    }

    private static String clamp(String s, int n) {
        if (s == null) return null;
        String t = s.trim();
        return t.length() <= n ? t : t.substring(0, n);
    }

    /**
     * 降级结论。
     *
     * <p>空帧（无检出目标）时不会真的调用大模型，此时 suggestion 要跟着 reason 走，
     * 否则会出现「未调用大模型」与「未能获取研判意见」两条互相矛盾的表述。
     */
    private AiReviewDTO fallback(String reason, String risk) {
        AiReviewDTO dto = new AiReviewDTO();
        dto.setVerdict("uncertain");
        dto.setRiskLevel(risk);
        dto.setReason(reason);
        dto.setSuggestion(EMPTY_FRAME.equals(reason)
                ? "本帧未检出病害目标，无需复核"
                : "未能获取大模型研判意见，请以视觉模型结果为准");
        dto.setCitations(List.of());
        dto.setModel(null);
        dto.setLatencyMs(null);
        dto.setSource("fallback");
        return dto;
    }
}

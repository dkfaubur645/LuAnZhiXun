package com.luan.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.luan.common.BizException;
import com.luan.dto.AiReviewDTO;
import com.luan.dto.IssueCreateDTO;
import com.luan.entity.*;
import com.luan.mapper.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.concurrent.ThreadLocalRandom;
import java.util.stream.Collectors;

@Service
public class IssueService {

    /** 与 RDD2022 数据集定义一致: D00 纵向裂缝 / D10 横向裂缝 / D20 龟裂 / D40 坑洞 */
    private static final Map<String, String> CLASS_CN = Map.of(
            "D00", "纵向裂缝", "D10", "横向裂缝", "D20", "龟裂", "D40", "坑洞");

    private static final DateTimeFormatter FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm");
    private static final int MAX_ACTIVE_ORDERS_PER_REPAIRER = 3;
    private static final int AUTO_ASSIGN_DEADLINE_HOURS = 24;
    private static final Set<String> ACTIVE_ORDER_STATUS = Set.of(
            "assigned", "processing", "ai_passed", "ai_rejected");

    private final RoadIssueMapper issueMapper;
    private final DetectionRecordMapper recordMapper;
    private final DetectionDetailMapper detailMapper;
    private final RiskAssessmentMapper riskMapper;
    private final CameraMapper cameraMapper;
    private final WorkOrderMapper orderMapper;
    private final WorkOrderLogMapper orderLogMapper;
    private final UserMapper userMapper;

    @Transactional
    public RoadIssue create(Long userId, IssueCreateDTO dto) {
        RoadIssue issue = new RoadIssue();
        issue.setUserId(userId);
        issue.setRecordId(dto.getRecordId());
        issue.setTitle(dto.getTitle());
        issue.setDescription(dto.getDescription());
        issue.setLocation(dto.getLocation());
        issue.setStatus("open");
        issue.setIsDemo(false);
        issue.setCreateTime(LocalDateTime.now());
        if (dto.getRecordId() != null) {
            DetectionRecord rec = recordMapper.selectById(dto.getRecordId());
            if (rec == null) throw new BizException("关联检测记录不存在");
            issue.setImageUrl(rec.getImageUrl());
            issue.setIssueType("damage");
            issue.setSeverity(rec.getRiskLevel());
            issue.setCameraId(rec.getCameraId());
        }
        issueMapper.insert(issue);
        return issue;
    }

    /** 双检均确认存在目标时创建问题；后续由自动派单流程创建工单。 */
    @Transactional
    public RoadIssue autoCreateFromDetection(DetectionRecord rec, List<DetectionDetail> details) {
        if (details == null || details.isEmpty() || rec == null
                || !"confirm".equals(rec.getAiVerdict())) return null;

        DetectionDetail top = details.stream()
                .max(Comparator.comparing(d -> d.getConfidence() == null ? 0 : d.getConfidence()))
                .orElse(null);
        if (top == null) return null;
        String cls = top.getClassName();
        double conf = top.getConfidence() == null ? 0 : top.getConfidence();

        // 摄像头位置: 优先取设备台账, 没有则用默认桩号
        String location = "未标注点位";
        String camCode = "";
        if (rec.getCameraId() != null) {
            Camera cam = cameraMapper.selectById(rec.getCameraId());
            if (cam != null) {
                if (cam.getLocation() != null && !cam.getLocation().isBlank()) location = cam.getLocation();
                camCode = cam.getCameraCode() == null ? "" : cam.getCameraCode();
            }
        }
        String cn = CLASS_CN.getOrDefault(cls, cls);
        String allClasses = details.stream()
                .map(DetectionDetail::getClassName)
                .filter(Objects::nonNull)
                .distinct()
                .map(c -> CLASS_CN.getOrDefault(c, c))
                .collect(Collectors.joining("、"));
        String timeStr = rec.getCreateTime() == null ? "" : rec.getCreateTime().format(FMT);

        // 一条检测记录只对应一条问题，避免重复回调造成重复数据；不同检测记录不再合并。
        RoadIssue exist = issueMapper.selectOne(new QueryWrapper<RoadIssue>()
                .eq("record_id", rec.getId()).last("limit 1"));

        String desc = (camCode.isBlank() ? "" : "摄像头 " + camCode + " ")
                + timeStr + " 巡检发现" + cn + "(置信度 " + String.format("%.1f", conf * 100) + "%), "
                + "本帧共检出 " + details.size() + " 处目标, 需处置。";

        if (exist != null) {
            exist.setRecordId(rec.getId());
            exist.setCameraId(rec.getCameraId());
            exist.setIssueType("damage");
            exist.setClassName(cls);
            exist.setConfidence(conf);
            exist.setSeverity(rec.getRiskLevel());
            exist.setTitle(location + " 检出" + allClasses);
            exist.setDescription(desc);
            exist.setImageUrl(rec.getImageUrl());
            exist.setAiVerdict(rec.getAiVerdict());
            exist.setAiRiskLevel(rec.getAiRiskLevel());
            exist.setAiReason(rec.getAiReason());
            exist.setAiSuggestion(rec.getAiSuggestion());
            exist.setAiCitations(rec.getAiCitations());
            exist.setAiModel(rec.getAiModel());
            exist.setAiLatencyMs(rec.getAiLatencyMs());
            exist.setAiSource(rec.getAiSource());
            exist.setAiVisualDesc(rec.getAiVisualDesc());
            exist.setUpdateTime(LocalDateTime.now());
            issueMapper.updateById(exist);
            return exist;
        }

        RoadIssue issue = new RoadIssue();
        issue.setUserId(rec.getUserId());
        issue.setRecordId(rec.getId());
        issue.setCameraId(rec.getCameraId());
        issue.setIssueType("damage");
        issue.setClassName(cls);
        issue.setConfidence(conf);
        issue.setSeverity(rec.getRiskLevel());
        issue.setTitle(location + " 检出" + allClasses);
        issue.setDescription(desc);
        issue.setLocation(location);
        issue.setImageUrl(rec.getImageUrl());
        issue.setAiVerdict(rec.getAiVerdict());
        issue.setAiRiskLevel(rec.getAiRiskLevel());
        issue.setAiReason(rec.getAiReason());
        issue.setAiSuggestion(rec.getAiSuggestion());
        issue.setAiCitations(rec.getAiCitations());
        issue.setAiModel(rec.getAiModel());
        issue.setAiLatencyMs(rec.getAiLatencyMs());
        issue.setAiSource(rec.getAiSource());
        issue.setAiVisualDesc(rec.getAiVisualDesc());
        issue.setStatus("open");
        issue.setIsDemo(false);
        issue.setCreateTime(LocalDateTime.now());
        issueMapper.insert(issue);
        return issue;
    }

    /**
     * 把异步完成的大模型复核结论补写到关联问题。
     *
     * <p>检测接口为了不被几十秒的视觉复核拖慢，会先把记录落库再交给后台线程复核；
     * 复核完成后由本方法把 ai_* 系列字段同步到 recordId 对应的问题（新建或合并的都覆盖）。</p>
     */
    @Transactional
    public void syncAiReview(Long recordId, List<DetectionDetail> details, AiReviewDTO rv) {
        if (recordId == null || rv == null || "fallback".equals(rv.getSource())) return;
        List<DetectionDetail> safeDetails = details == null ? List.of() : details;
        String cites = (rv.getCitations() == null || rv.getCitations().isEmpty())
                ? null : String.join(" | ", rv.getCitations());

        DetectionRecord rec = recordMapper.selectById(recordId);
        if (rec == null) return;

        boolean yoloPositive = !safeDetails.isEmpty();
        boolean aiConfirmed = "confirm".equals(rv.getVerdict());
        RoadIssue issue = issueMapper.selectOne(new QueryWrapper<RoadIssue>()
                .eq("record_id", recordId).orderByDesc("create_time").last("limit 1"));
        if (issue == null) {
            if (yoloPositive && aiConfirmed) {
                issue = autoCreateFromDetection(rec, safeDetails);
            }
            if (issue == null && needsManualReview(yoloPositive, rv)) {
                issue = createMismatchIssue(rec, safeDetails, rv, cites);
            }
        }
        if (issue == null) return;

        applyAiReview(issue, rv, cites);
        issueMapper.updateById(issue);

        // 双检一致确认有病害：直接进入自动派单。
        if (yoloPositive && aiConfirmed
                && ("open".equals(issue.getStatus()) || "assessed".equals(issue.getStatus()))) {
            autoAssignIfAvailable(issue, rec);
        }
    }

    /** 单方检出、结论冲突或存疑时进入人工审核。 */
    private boolean needsManualReview(boolean yoloPositive, AiReviewDTO rv) {
        if (rv == null || rv.getVerdict() == null) return false;
        if (yoloPositive) return !"confirm".equals(rv.getVerdict());
        return "confirm".equals(rv.getVerdict()) || "uncertain".equals(rv.getVerdict());
    }

    /** 单方检出或双检冲突时创建待人工审核问题。 */
    private RoadIssue createMismatchIssue(DetectionRecord rec, List<DetectionDetail> details,
                                          AiReviewDTO rv, String cites) {
        String location = resolveLocation(rec.getCameraId());
        String target = "道路病害";
        boolean yoloPositive = !details.isEmpty();
        String titleSuffix;
        String description;
        if (yoloPositive && "reject".equals(rv.getVerdict())) {
            titleSuffix = " 双检结论冲突";
            description = "YOLO 已检出风险目标，但视觉大模型判定无风险，需人工审核并手动派单。";
        } else if (yoloPositive) {
            titleSuffix = " 双检存疑待核";
            description = "YOLO 已检出风险目标，视觉大模型无法确认，需人工审核并手动派单。";
        } else if ("confirm".equals(rv.getVerdict())) {
            titleSuffix = " AI单方检出" + target;
            description = "YOLO 未检出目标，但视觉大模型识别出风险，需人工审核并手动派单。";
        } else {
            titleSuffix = " AI复核存疑";
            description = "YOLO 未检出目标，视觉大模型也无法确认，需人工审核判断。";
        }

        DetectionDetail top = details.stream()
                .max(Comparator.comparing(d -> d.getConfidence() == null ? 0 : d.getConfidence()))
                .orElse(null);

        RoadIssue issue = new RoadIssue();
        issue.setUserId(rec.getUserId());
        issue.setRecordId(rec.getId());
        issue.setCameraId(rec.getCameraId());
        issue.setIssueType("damage");
        if (top != null) {
            issue.setClassName(top.getClassName());
            issue.setConfidence(top.getConfidence());
        }
        // 有 YOLO 检出时保留规则定级，便于人工审核时对照 AI 定级。
        issue.setSeverity(yoloPositive && rec.getRiskLevel() != null
                ? rec.getRiskLevel() : rv.getRiskLevel());
        issue.setTitle(location + titleSuffix);
        issue.setDescription(description
                + (rv.getVisualDesc() == null || rv.getVisualDesc().isBlank() ? "" : "。模型读图所见：" + rv.getVisualDesc())
                + (rv.getReason() == null || rv.getReason().isBlank() ? "" : "。研判依据：" + rv.getReason())
                + (rv.getSuggestion() == null || rv.getSuggestion().isBlank() ? "" : "。建议：" + rv.getSuggestion()));
        issue.setLocation(location);
        issue.setImageUrl(rec.getImageUrl());
        issue.setStatus("open");
        issue.setIsDemo(false);
        issue.setCreateTime(LocalDateTime.now());
        applyAiReview(issue, rv, cites);
        issueMapper.insert(issue);
        return issue;
    }

    /**
     * 双检一致时自动派单。只在未闭环工单数少于 3 的处置员中随机选择，
     * 时限固定为 24 小时；没有可用处置员时保留问题给人工派单。
     */
    private void autoAssignIfAvailable(RoadIssue issue, DetectionRecord rec) {
        Long orderCount = orderMapper.selectCount(
                new QueryWrapper<WorkOrder>().eq("issue_id", issue.getId()));
        if (orderCount != null && orderCount > 0) return;

        User assignee = selectAvailableRepairer();
        if (assignee == null) {
            String note = "当前所有处置员均有 3 个未闭环工单，已转人工派单。";
            if (issue.getDescription() == null || !issue.getDescription().contains(note)) {
                issue.setDescription((issue.getDescription() == null ? "" : issue.getDescription()) + note);
                issue.setUpdateTime(LocalDateTime.now());
                issueMapper.updateById(issue);
            }
            return;
        }

        WorkOrder order = new WorkOrder();
        order.setIssueId(issue.getId());
        order.setAssigneeId(assignee.getId());
        order.setStatus("assigned");
        order.setAiStatus("pending");
        order.setManualStatus("pending");
        order.setDeadline(LocalDateTime.now().plusHours(AUTO_ASSIGN_DEADLINE_HOURS));
        order.setCreateTime(LocalDateTime.now());
        orderMapper.insert(order);

        String assigneeName = assignee.getNickname() == null || assignee.getNickname().isBlank()
                ? assignee.getUsername() : assignee.getNickname();
        WorkOrderLog log = new WorkOrderLog();
        log.setWorkOrderId(order.getId());
        log.setAction("auto_assign");
        log.setFromStatus(null);
        log.setToStatus("assigned");
        log.setOperatorId(rec.getUserId());
        log.setRemark("YOLO 与大模型均确认存在病害，自动派单给 " + assigneeName + "，处理时限 24 小时");
        log.setCreateTime(LocalDateTime.now());
        orderLogMapper.insert(log);

        issue.setStatus("assigned");
        issue.setUpdateTime(LocalDateTime.now());
        issueMapper.updateById(issue);
    }

    private synchronized User selectAvailableRepairer() {
        List<User> repairers = userMapper.selectList(
                new QueryWrapper<User>().eq("role", "repairer"));
        List<User> available = new ArrayList<>();
        for (User user : repairers) {
            Long active = orderMapper.selectCount(new QueryWrapper<WorkOrder>()
                    .eq("assignee_id", user.getId())
                    .in("status", ACTIVE_ORDER_STATUS));
            if (active == null || active < MAX_ACTIVE_ORDERS_PER_REPAIRER) {
                available.add(user);
            }
        }
        if (available.isEmpty()) return null;
        return available.get(ThreadLocalRandom.current().nextInt(available.size()));
    }

    private void applyAiReview(RoadIssue issue, AiReviewDTO rv, String cites) {
        issue.setAiVerdict(rv.getVerdict());
        issue.setAiRiskLevel(rv.getRiskLevel());
        issue.setAiReason(rv.getReason());
        issue.setAiSuggestion(rv.getSuggestion());
        issue.setAiCitations(cites);
        issue.setAiModel(rv.getModel());
        issue.setAiLatencyMs(rv.getLatencyMs());
        issue.setAiSource(rv.getSource());
        issue.setAiVisualDesc(rv.getVisualDesc());
        issue.setUpdateTime(LocalDateTime.now());
    }

    private String resolveLocation(Long cameraId) {
        if (cameraId == null) return "未标注点位";
        Camera cam = cameraMapper.selectById(cameraId);
        return cam != null && cam.getLocation() != null && !cam.getLocation().isBlank()
                ? cam.getLocation() : "未标注点位";
    }

    /**
     * 从历史检测记录归集问题(运维用): 按时间正序回放所有有检出的记录, 走同一套去重逻辑。
     * 用于新功能上线后把此前已入库的真实检测数据转成问题, 避免重复开工单。
     */
    @Transactional
    public int backfill() {
        List<DetectionRecord> recs = recordMapper.selectList(
                new QueryWrapper<DetectionRecord>().orderByAsc("create_time"));
        long before = issueMapper.selectCount(new QueryWrapper<>());
        for (DetectionRecord rec : recs) {
            List<DetectionDetail> details = detailMapper.selectList(
                    new QueryWrapper<DetectionDetail>().eq("record_id", rec.getId()));
            if (!details.isEmpty()) {
                autoCreateFromDetection(rec, details);
            }
            AiReviewDTO rv = reviewFromRecord(rec);
            if (rv != null) {
                syncAiReview(rec.getId(), details, rv);
            }
        }
        long after = issueMapper.selectCount(new QueryWrapper<>());
        return (int) (after - before);
    }

    private AiReviewDTO reviewFromRecord(DetectionRecord rec) {
        if (rec.getAiVerdict() == null || rec.getAiSource() == null
                || "fallback".equals(rec.getAiSource())) return null;
        AiReviewDTO rv = new AiReviewDTO();
        rv.setVerdict(rec.getAiVerdict());
        rv.setRiskLevel(rec.getAiRiskLevel());
        rv.setReason(rec.getAiReason());
        rv.setSuggestion(rec.getAiSuggestion());
        rv.setModel(rec.getAiModel());
        rv.setLatencyMs(rec.getAiLatencyMs());
        rv.setSource(rec.getAiSource());
        rv.setVisualDesc(rec.getAiVisualDesc());
        if (rec.getAiCitations() != null && !rec.getAiCitations().isBlank()) {
            rv.setCitations(List.of(rec.getAiCitations().split("\\s*\\|\\s*")));
        }
        return rv;
    }

    public Page<RoadIssue> page(String role, Long userId, String status, String issueType, long page, long size) {
        Page<RoadIssue> p = new Page<>(page, size);
        QueryWrapper<RoadIssue> qw = new QueryWrapper<>();
        if (!"admin".equals(role)) qw.eq("user_id", userId);
        if (status != null && !status.isBlank()) qw.eq("status", status);
        if (issueType != null && !issueType.isBlank() && !"all".equals(issueType)) qw.eq("issue_type", issueType);
        qw.orderByDesc("create_time");
        issueMapper.selectPage(p, qw);
        populateDetectionClasses(p.getRecords());
        int beforeFilter = p.getRecords().size();
        p.getRecords().removeIf(this::isUnconfirmedDetectionIssue);
        int removed = beforeFilter - p.getRecords().size();
        if (removed > 0) p.setTotal(Math.max(0, p.getTotal() - removed));
        return p;
    }

    /**
     * 人工审核列表：AI确认/存疑，或 YOLO 有目标但 AI 判无风险。
     */
    private boolean isUnconfirmedDetectionIssue(RoadIssue issue) {
        if (!"open".equals(issue.getStatus()) && !"assessed".equals(issue.getStatus())) return false;
        if (issue.getRecordId() == null) return false;
        boolean aiNeedsReview = "confirm".equals(issue.getAiVerdict())
                || "uncertain".equals(issue.getAiVerdict());
        boolean yoloConflicts = issue.getDetectionCount() != null
                && issue.getDetectionCount() > 0
                && !"confirm".equals(issue.getAiVerdict());
        return !aiNeedsReview && !yoloConflicts;
    }

    /** 批量补齐列表所需的实际检出类别，避免只展示最高置信度的单一类别。 */
    private void populateDetectionClasses(List<RoadIssue> issues) {
        if (issues == null || issues.isEmpty()) return;
        List<Long> recordIds = issues.stream().map(RoadIssue::getRecordId)
                .filter(Objects::nonNull).distinct().toList();
        if (recordIds.isEmpty()) return;

        Map<Long, List<DetectionDetail>> grouped = detailMapper.selectList(
                        new QueryWrapper<DetectionDetail>().in("record_id", recordIds))
                .stream().collect(Collectors.groupingBy(DetectionDetail::getRecordId));
        for (RoadIssue issue : issues) {
            List<DetectionDetail> ds = grouped.getOrDefault(issue.getRecordId(), List.of());
            issue.setDetectionCount(ds.size());
            if (ds.isEmpty()) {
                issue.setDetectedClasses(new ArrayList<>());
                continue;
            }
            Set<String> classes = new LinkedHashSet<>();
            for (DetectionDetail d : ds) {
                if (d.getClassName() != null) classes.add(d.getClassName());
            }
            issue.setDetectedClasses(new ArrayList<>(classes));
        }
    }

    public Map<String, Object> get(Long id) {
        RoadIssue issue = issueMapper.selectById(id);
        if (issue == null) throw new BizException("问题不存在");
        Map<String, Object> m = new HashMap<>();
        m.put("issue", issue);
        m.put("assessment", riskMapper.selectOne(
                new QueryWrapper<RiskAssessment>()
                        .eq("issue_id", id).orderByDesc("create_time").last("limit 1")));
        if (issue.getRecordId() != null) {
            m.put("record", recordMapper.selectById(issue.getRecordId()));
            m.put("details", detailMapper.selectList(
                    new QueryWrapper<DetectionDetail>().eq("record_id", issue.getRecordId())));
        }
        return m;
    }

    /** 风险评估: 业务规则计算, 与模型置信度解耦, 结果落库可追溯 */
    @Transactional
    public RiskAssessment assess(Long issueId) {
        RoadIssue issue = issueMapper.selectById(issueId);
        if (issue == null) throw new BizException("问题不存在");
        if (!"open".equals(issue.getStatus()) && !"assessed".equals(issue.getStatus()))
            throw new BizException("当前状态(" + issue.getStatus() + ")不允许评估");

        List<DetectionDetail> details = issue.getRecordId() == null ? List.of()
                : detailMapper.selectList(new QueryWrapper<DetectionDetail>()
                        .eq("record_id", issue.getRecordId()));
        String[] r = RiskRule.evaluate(details);

        RiskAssessment a = new RiskAssessment();
        a.setIssueId(issueId);
        a.setLevel(r[0]);
        a.setScore(Integer.parseInt(r[1]));
        a.setBasis(r[2]);
        a.setEvaluator("rule_v1");
        a.setCreateTime(LocalDateTime.now());
        riskMapper.insert(a);

        issue.setStatus("assessed");
        // 规则评估不能被 AI 的较低定级覆盖；人工审核和工单沿用两者中的较高风险。
        issue.setSeverity(higherRisk(r[0], issue.getAiRiskLevel()));
        issueMapper.updateById(issue);
        return a;
    }

    private String higherRisk(String first, String second) {
        return riskRank(second) > riskRank(first) ? second : first;
    }

    private int riskRank(String level) {
        if ("critical".equals(level)) return 4;
        if ("high".equals(level)) return 3;
        if ("medium".equals(level)) return 2;
        if ("low".equals(level)) return 1;
        return 0;
    }

    /**
     * 人工审核: 管理员结合证据图与规则评估结果判断"修还是不修"。
     * 未评估(open)时自动先完成规则评估并留痕, 无需管理员单独点"评估"。
     * pass=true  -> repair (确认维修, 可派单)
     * pass=false -> ignored (无需维修, 该问题终结; 后续若病害恶化, 新帧会重新生成问题)
     */
    @Transactional
    public RoadIssue review(Long issueId, boolean pass, String remark) {
        RoadIssue issue = issueMapper.selectById(issueId);
        if (issue == null) throw new BizException("问题不存在");
        if ("open".equals(issue.getStatus())) {
            assess(issueId); // 自动完成规则评估, 结果落库可追溯
            issue = issueMapper.selectById(issueId);
        }
        if (!"assessed".equals(issue.getStatus()))
            throw new BizException("当前状态(" + issue.getStatus() + ")不允许人工审核");
        issue.setStatus(pass ? "repair" : "ignored");
        issue.setReviewRemark(remark);
        issue.setReviewTime(LocalDateTime.now());
        issue.setUpdateTime(LocalDateTime.now());
        issueMapper.updateById(issue);
        return issue;
    }

    public IssueService(RoadIssueMapper issueMapper, DetectionRecordMapper recordMapper,
                        DetectionDetailMapper detailMapper, RiskAssessmentMapper riskMapper,
                        CameraMapper cameraMapper, WorkOrderMapper orderMapper,
                        WorkOrderLogMapper orderLogMapper, UserMapper userMapper) {
        this.issueMapper = issueMapper;
        this.recordMapper = recordMapper;
        this.detailMapper = detailMapper;
        this.riskMapper = riskMapper;
        this.cameraMapper = cameraMapper;
        this.orderMapper = orderMapper;
        this.orderLogMapper = orderLogMapper;
        this.userMapper = userMapper;
    }
}

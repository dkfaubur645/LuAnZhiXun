package com.luan.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.UpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.luan.common.BizException;
import com.luan.common.UserContext;
import com.luan.dto.ActionDTO;
import com.luan.dto.AssignDTO;
import com.luan.dto.DetectItemDTO;
import com.luan.dto.DetectResponseDTO;
import com.luan.dto.WorkOrderVO;
import com.luan.entity.*;
import com.luan.mapper.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.time.LocalDateTime;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 工单流转:
 *   assigned  已派单(管理员派给维修人员)
 *   processing 维修中(维修人员接单)
 *   ai_passed / ai_rejected 模型审核结果(维修人员上传维修后照片, 模型复核是否还有病害)
 *   closed     人工复检通过 -> 工单终止
 * 人工复检驳回则退回 processing 重新维修。
 */
@Service
public class WorkOrderService {

    /** 模型复核判定阈值: 残留目标置信度低于该值视为已修复 */
    private static final double AI_REVIEW_CONF = 0.40;

    private static final Set<String> ALLOWED_EXT = Set.of("jpg", "jpeg", "png");

    private final WorkOrderMapper orderMapper;
    private final WorkOrderLogMapper logMapper;
    private final RoadIssueMapper issueMapper;
    private final UserMapper userMapper;
    private final DetectionService detectionService;

    @Value("${luan.upload-dir}")
    private String uploadDir;

    private void log(Long orderId, String action, String from, String to, String remark) {
        WorkOrderLog l = new WorkOrderLog();
        l.setWorkOrderId(orderId);
        l.setAction(action);
        l.setFromStatus(from);
        l.setToStatus(to);
        l.setOperatorId(UserContext.userId());
        l.setRemark(remark);
        l.setCreateTime(LocalDateTime.now());
        logMapper.insert(l);
    }

    /** 派单: admin 把已评估的问题派给 repairer（接口级鉴权见 WorkOrderController 的 @PreAuthorize） */
    @Transactional
    public WorkOrder assign(Long issueId, AssignDTO dto) {
        RoadIssue issue = issueMapper.selectById(issueId);
        if (issue == null) throw new BizException("问题不存在");
        if (!"repair".equals(issue.getStatus()))
            throw new BizException("问题须先完成风险评估并经人工审核确认维修后, 才能派单");
        User assignee = userMapper.selectById(dto.getAssigneeId());
        if (assignee == null || !"repairer".equals(assignee.getRole()))
            throw new BizException("指派对象必须是处置人员(repairer)");
        Long cnt = orderMapper.selectCount(new QueryWrapper<WorkOrder>().eq("issue_id", issueId));
        if (cnt > 0) throw new BizException("该问题已存在工单");

        WorkOrder o = new WorkOrder();
        o.setIssueId(issueId);
        o.setAssigneeId(dto.getAssigneeId());
        o.setStatus("assigned");
        o.setAiStatus("pending");
        o.setManualStatus("pending");
        // 所有派单统一 24 小时处理时限，前端不再允许选择。
        o.setDeadline(LocalDateTime.now().plusHours(24));
        o.setCreateTime(LocalDateTime.now());
        orderMapper.insert(o);
        log(o.getId(), "assign", null, "assigned", "派单给 " + assignee.getNickname());
        issue.setStatus("assigned");
        issueMapper.updateById(issue);
        return o;
    }

    private WorkOrder must(Long id) {
        WorkOrder o = orderMapper.selectById(id);
        if (o == null) throw new BizException("工单不存在");
        return o;
    }

    /** 接单: 维修人员開始处置 */
    @Transactional
    public WorkOrder start(Long id) {
        WorkOrder o = must(id);
        if ("repairer".equals(UserContext.role()) && !o.getAssigneeId().equals(UserContext.userId()))
            throw new BizException(403, "不是你的工单");
        // 接单接口保持幂等：重复请求、消息重试或网络超时重发时直接返回“维修中”工单。
        if ("processing".equals(o.getStatus())) {
            return o;
        }
        if (!"assigned".equals(o.getStatus()) && !"ai_rejected".equals(o.getStatus()))
            throw new BizException("当前状态(" + o.getStatus() + ")不能接单维修");
        String from = o.getStatus();
        // 原子状态迁移：并发双击时只有第一个请求能更新成功，其余请求返回维修中工单。
        int changed = orderMapper.update(null, new UpdateWrapper<WorkOrder>()
                .eq("id", id)
                .in("status", "assigned", "ai_rejected")
                .set("status", "processing"));
        if (changed == 0) {
            WorkOrder latest = must(id);
            if ("processing".equals(latest.getStatus())) {
                return latest;
            }
            throw new BizException("当前状态(" + latest.getStatus() + ")不能接单维修");
        }
        o.setStatus("processing");
        log(id, from.equals("ai_rejected") ? "rework" : "start", from, "processing", null);
        return o;
    }

    /**
     * 维修完成: 上传维修后现场照片 -> 交给模型复核 -> 通过进入人工复检, 未通过退回重修。
     */
    @Transactional
    public WorkOrder submitRepair(Long id, MultipartFile file, String remark) throws Exception {
        WorkOrder o = must(id);
        if (!"processing".equals(o.getStatus()) && !"ai_rejected".equals(o.getStatus()))
            throw new BizException("当前状态(" + o.getStatus() + ")不能提交维修结果");
        if ("repairer".equals(UserContext.role()) && !o.getAssigneeId().equals(UserContext.userId()))
            throw new BizException(403, "不是你的工单");
        if (file == null || file.isEmpty()) throw new BizException("请上传维修后的现场照片");
        if (remark == null || remark.isBlank()) throw new BizException("维修说明不能为空");

        String ext = Optional.ofNullable(file.getOriginalFilename())
                .filter(f -> f.contains("."))
                .map(f -> f.substring(f.lastIndexOf('.') + 1).toLowerCase()).orElse("");
        if (!ALLOWED_EXT.contains(ext)) throw new BizException("仅支持 jpg/jpeg/png 图片");
        if (file.getSize() > 10 * 1024 * 1024) throw new BizException("图片大小需在 10MB 以内");

        Path dir = Paths.get(uploadDir).toAbsolutePath();
        Files.createDirectories(dir);
        String filename = UUID.randomUUID() + "." + ext;
        file.transferTo(dir.resolve(filename).toFile());

        o.setRepairImageUrl("/uploads/" + filename);
        o.setRepairRemark(remark);
        o.setRepairTime(LocalDateTime.now());

        // ---- 模型复核: 与原问题同一类任务 ----
        DetectResponseDTO ai;
        try {
            ai = detectionService.detectImageFile(dir.resolve(filename));
        } catch (Exception e) {
            log.error("维修复核 AI 调用失败", e);
            throw new BizException("模型复核失败: " + e.getMessage());
        }
        List<DetectItemDTO> items = (ai.getResults() == null) ? List.of() : ai.getResults();
        DetectItemDTO top = items.stream()
                .max(Comparator.comparing(d -> d.getConfidence() == null ? 0.0 : d.getConfidence()))
                .orElse(null);
        double maxConf = (top == null || top.getConfidence() == null) ? 0.0 : top.getConfidence();
        boolean pass = items.isEmpty() || maxConf < AI_REVIEW_CONF;

        String from = o.getStatus();
        o.setAiStatus(pass ? "pass" : "reject");
        o.setAiConfidence(maxConf);
        o.setAiBasis(pass
                ? "模型复核未检出残留病害，维修合格"
                : "模型复核仍检出" + (top == null ? "病害" : top.getClassName())
                  + "(置信度 " + String.format("%.1f", maxConf * 100) + "%)，疑似未修复，请返工");
        o.setAiTime(LocalDateTime.now());
        o.setStatus(pass ? "ai_passed" : "ai_rejected");
        o.setManualStatus("pending");
        orderMapper.updateById(o);
        log(id, pass ? "ai_pass" : "ai_reject", from, o.getStatus(),
                o.getAiBasis() + "；维修说明：" + remark);
        return o;
    }

    /** 人工复检: 管理员确认 -> 通过则工单终止(closed), 驳回退回维修 */
    @Transactional
    public WorkOrder manualReview(Long id, ActionDTO dto) {
        WorkOrder o = must(id);
        if (!"ai_passed".equals(o.getStatus()))
            throw new BizException("仅模型审核通过的工单可人工复检, 当前状态: " + o.getStatus());
        boolean pass = Boolean.TRUE.equals(dto.getPass());
        o.setManualStatus(pass ? "pass" : "reject");
        o.setManualRemark(dto.getRemark());
        o.setManualReviewer(UserContext.userId());
        o.setManualTime(LocalDateTime.now());
        if (pass) {
            o.setStatus("closed");
            o.setFinishTime(LocalDateTime.now());
        } else {
            o.setStatus("processing");
        }
        orderMapper.updateById(o);
        log(id, pass ? "manual_pass" : "manual_reject", "ai_passed", o.getStatus(), dto.getRemark());

        RoadIssue issue = issueMapper.selectById(o.getIssueId());
        if (issue != null) {
            issue.setStatus(pass ? "closed" : "assigned");
            issueMapper.updateById(issue);
        }
        return o;
    }

    private WorkOrderVO toVO(WorkOrder o, Map<Long, User> users, Map<Long, RoadIssue> issues) {
        WorkOrderVO v = new WorkOrderVO();
        v.setId(o.getId());
        v.setIssueId(o.getIssueId());
        v.setAssigneeId(o.getAssigneeId());
        v.setStatus(o.getStatus());
        v.setDeadline(o.getDeadline());
        v.setRepairImageUrl(o.getRepairImageUrl());
        v.setRepairRemark(o.getRepairRemark());
        v.setRepairTime(o.getRepairTime());
        v.setAiStatus(o.getAiStatus());
        v.setAiConfidence(o.getAiConfidence());
        v.setAiBasis(o.getAiBasis());
        v.setAiTime(o.getAiTime());
        v.setManualStatus(o.getManualStatus());
        v.setManualRemark(o.getManualRemark());
        v.setManualReviewer(o.getManualReviewer());
        v.setManualTime(o.getManualTime());
        v.setFinishTime(o.getFinishTime());
        v.setCreateTime(o.getCreateTime());
        v.setUpdateTime(o.getUpdateTime());

        RoadIssue issue = issues.get(o.getIssueId());
        if (issue != null) {
            v.setIssueTitle(issue.getTitle());
            v.setIssueLocation(issue.getLocation());
            v.setIssueType(issue.getIssueType());
            v.setClassName(issue.getClassName());
            v.setIssueImageUrl(issue.getImageUrl());
            v.setSeverity(issue.getSeverity());
        }
        User a = users.get(o.getAssigneeId());
        if (a != null) v.setAssigneeName(a.getNickname() == null ? a.getUsername() : a.getNickname());
        User r = users.get(o.getManualReviewer());
        if (r != null) v.setReviewerName(r.getNickname() == null ? r.getUsername() : r.getNickname());
        return v;
    }

    private Map<Long, User> loadUsers(Collection<Long> ids) {
        if (ids.isEmpty()) return Map.of();
        return userMapper.selectList(new QueryWrapper<User>().in("id", ids))
                .stream().collect(Collectors.toMap(User::getId, u -> u, (a, b) -> a));
    }

    private Map<Long, RoadIssue> loadIssues(Collection<Long> ids) {
        if (ids.isEmpty()) return Map.of();
        return issueMapper.selectList(new QueryWrapper<RoadIssue>().in("id", ids))
                .stream().collect(Collectors.toMap(RoadIssue::getId, i -> i, (a, b) -> a));
    }

    /** 列表: repairer 只看自己的; 支持按状态/类型过滤 */
    public Page<WorkOrderVO> page(String role, Long userId, String status, String issueType, long page, long size) {
        Page<WorkOrder> p = new Page<>(page, size);
        QueryWrapper<WorkOrder> qw = new QueryWrapper<>();
        if ("repairer".equals(role)) qw.eq("assignee_id", userId);
        if (status != null && !status.isBlank() && !"all".equals(status)) qw.eq("status", status);
        qw.orderByDesc("create_time");
        orderMapper.selectPage(p, qw);

        List<WorkOrder> rows = p.getRecords();
        Set<Long> issueIds = rows.stream().map(WorkOrder::getIssueId).filter(Objects::nonNull).collect(Collectors.toSet());
        Set<Long> userIds = new HashSet<>();
        rows.forEach(o -> {
            if (o.getAssigneeId() != null) userIds.add(o.getAssigneeId());
            if (o.getManualReviewer() != null) userIds.add(o.getManualReviewer());
        });
        Map<Long, RoadIssue> issues = loadIssues(issueIds);
        Map<Long, User> users = loadUsers(userIds);

        List<WorkOrderVO> voList = rows.stream().map(o -> toVO(o, users, issues)).collect(Collectors.toList());
        if (issueType != null && !issueType.isBlank() && !"all".equals(issueType)) {
            voList = voList.stream().filter(v -> issueType.equals(v.getIssueType())).collect(Collectors.toList());
        }
        Page<WorkOrderVO> vo = new Page<>(p.getCurrent(), p.getSize(), p.getTotal());
        vo.setRecords(voList);
        return vo;
    }

    public Map<String, Object> get(Long id) {
        WorkOrder o = must(id);
        Map<Long, RoadIssue> issues = loadIssues(List.of(o.getIssueId()));
        Set<Long> uids = new HashSet<>();
        if (o.getAssigneeId() != null) uids.add(o.getAssigneeId());
        if (o.getManualReviewer() != null) uids.add(o.getManualReviewer());
        Map<String, Object> m = new HashMap<>();
        m.put("order", toVO(o, loadUsers(uids), issues));
        m.put("issue", issues.get(o.getIssueId()));
        m.put("logs", logMapper.selectList(
                new QueryWrapper<WorkOrderLog>().eq("work_order_id", id).orderByAsc("create_time")));
        return m;
    }

    public WorkOrderService(WorkOrderMapper orderMapper, WorkOrderLogMapper logMapper,
                            RoadIssueMapper issueMapper, UserMapper userMapper,
                            DetectionService detectionService) {
        this.orderMapper = orderMapper;
        this.logMapper = logMapper;
        this.issueMapper = issueMapper;
        this.userMapper = userMapper;
        this.detectionService = detectionService;
    }

    private static final Logger log = LoggerFactory.getLogger(WorkOrderService.class);
}

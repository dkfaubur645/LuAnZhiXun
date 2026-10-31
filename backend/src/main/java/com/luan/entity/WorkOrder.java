package com.luan.entity;

import com.baomidou.mybatisplus.annotation.*;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import java.time.LocalDateTime;

/**
 * 工单状态机:
 *   assigned(已派单) -> processing(维修中)
 *   -> ai_passed(模型审核通过) / ai_rejected(模型审核未通过, 退回维修)
 *   -> closed(人工复检通过, 工单终止) / 复检驳回退回 processing
 */
@TableName("work_order")
public class WorkOrder {

    @JsonSerialize(using = ToStringSerializer.class)
    private Long id;
    @JsonSerialize(using = ToStringSerializer.class)
    private Long issueId;
    @JsonSerialize(using = ToStringSerializer.class)
    private Long assigneeId;
    private String status;
    private LocalDateTime deadline;

    /** 维修证据 */
    private String repairImageUrl;
    private String repairRemark;
    private LocalDateTime repairTime;

    /** 模型审核 */
    private String aiStatus;
    private Double aiConfidence;
    private String aiBasis;
    private LocalDateTime aiTime;

    /** 人工复检 */
    private String manualStatus;
    private String manualRemark;
    @JsonSerialize(using = ToStringSerializer.class)
    private Long manualReviewer;
    private LocalDateTime manualTime;

    /** 工单终止时间 */
    private LocalDateTime finishTime;

    private LocalDateTime createTime;
    private LocalDateTime updateTime;

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Long getIssueId() {
        return issueId;
    }

    public void setIssueId(Long issueId) {
        this.issueId = issueId;
    }

    public Long getAssigneeId() {
        return assigneeId;
    }

    public void setAssigneeId(Long assigneeId) {
        this.assigneeId = assigneeId;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public LocalDateTime getDeadline() {
        return deadline;
    }

    public void setDeadline(LocalDateTime deadline) {
        this.deadline = deadline;
    }

    public String getRepairImageUrl() {
        return repairImageUrl;
    }

    public void setRepairImageUrl(String repairImageUrl) {
        this.repairImageUrl = repairImageUrl;
    }

    public String getRepairRemark() {
        return repairRemark;
    }

    public void setRepairRemark(String repairRemark) {
        this.repairRemark = repairRemark;
    }

    public LocalDateTime getRepairTime() {
        return repairTime;
    }

    public void setRepairTime(LocalDateTime repairTime) {
        this.repairTime = repairTime;
    }

    public String getAiStatus() {
        return aiStatus;
    }

    public void setAiStatus(String aiStatus) {
        this.aiStatus = aiStatus;
    }

    public Double getAiConfidence() {
        return aiConfidence;
    }

    public void setAiConfidence(Double aiConfidence) {
        this.aiConfidence = aiConfidence;
    }

    public String getAiBasis() {
        return aiBasis;
    }

    public void setAiBasis(String aiBasis) {
        this.aiBasis = aiBasis;
    }

    public LocalDateTime getAiTime() {
        return aiTime;
    }

    public void setAiTime(LocalDateTime aiTime) {
        this.aiTime = aiTime;
    }

    public String getManualStatus() {
        return manualStatus;
    }

    public void setManualStatus(String manualStatus) {
        this.manualStatus = manualStatus;
    }

    public String getManualRemark() {
        return manualRemark;
    }

    public void setManualRemark(String manualRemark) {
        this.manualRemark = manualRemark;
    }

    public Long getManualReviewer() {
        return manualReviewer;
    }

    public void setManualReviewer(Long manualReviewer) {
        this.manualReviewer = manualReviewer;
    }

    public LocalDateTime getManualTime() {
        return manualTime;
    }

    public void setManualTime(LocalDateTime manualTime) {
        this.manualTime = manualTime;
    }

    public LocalDateTime getFinishTime() {
        return finishTime;
    }

    public void setFinishTime(LocalDateTime finishTime) {
        this.finishTime = finishTime;
    }

    public LocalDateTime getCreateTime() {
        return createTime;
    }

    public void setCreateTime(LocalDateTime createTime) {
        this.createTime = createTime;
    }

    public LocalDateTime getUpdateTime() {
        return updateTime;
    }

    public void setUpdateTime(LocalDateTime updateTime) {
        this.updateTime = updateTime;
    }
}

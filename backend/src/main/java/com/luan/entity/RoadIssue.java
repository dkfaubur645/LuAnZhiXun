package com.luan.entity;

import com.baomidou.mybatisplus.annotation.*;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import java.time.LocalDateTime;
import java.util.List;

@TableName("road_issue")
public class RoadIssue {

    /** 大整数 ID 以字符串下发, 避免前端 JS 精度丢失 */
    @JsonSerialize(using = ToStringSerializer.class)
    private Long id;
    @JsonSerialize(using = ToStringSerializer.class)
    private Long recordId;
    @JsonSerialize(using = ToStringSerializer.class)
    private Long userId;
    @JsonSerialize(using = ToStringSerializer.class)
    private Long cameraId;
    private String title;
    private String description;
    private String location;
    private String imageUrl;
    private String status;
    /** 当前仅使用 damage 病害；字段保留用于兼容已有数据库。 */
    private String issueType;
    /** 病害类别原代号: D00/D10/D20/D40 */
    private String className;
    /** 生成/更新该问题时的最高置信度 */
    private Double confidence;
    /** 冗余风险等级, 便于列表展示 */
    private String severity;
    /** 大模型复核结论: confirm 确认 / reject 误报 / uncertain 存疑 */
    private String aiVerdict;
    /** 大模型给出的风险等级(与 severity 对比即为双检分歧) */
    private String aiRiskLevel;
    /** 大模型研判依据 */
    private String aiReason;
    /** 大模型处置建议(带规范依据) */
    private String aiSuggestion;
    /** 引用的知识库规范条文 */
    private String aiCitations;
    /** 大模型名称 */
    private String aiModel;
    /** 大模型调用耗时(毫秒) */
    private Integer aiLatencyMs;
    /** 复核来源：dashscope-vl 视觉复核 / fallback 降级 */
    private String aiSource;
    /** 视觉通道留痕：大模型自述"在图里看到了什么" */
    private String aiVisualDesc;
    /** 非持久化：该问题关联检测帧中实际出现的全部病害类别，供列表展示 */
    @TableField(exist = false)
    private List<String> detectedClasses;
    /** 非持久化：该问题关联检测帧的检出目标数量 */
    @TableField(exist = false)
    private Integer detectionCount;
    /** 人工审核意见(管理员判断修/不修时填写) */
    private String reviewRemark;
    /** 人工审核时间 */
    private LocalDateTime reviewTime;
    private Boolean isDemo;
    private LocalDateTime createTime;
    private LocalDateTime updateTime;

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Long getRecordId() {
        return recordId;
    }

    public void setRecordId(Long recordId) {
        this.recordId = recordId;
    }

    public Long getUserId() {
        return userId;
    }

    public void setUserId(Long userId) {
        this.userId = userId;
    }

    public Long getCameraId() {
        return cameraId;
    }

    public void setCameraId(Long cameraId) {
        this.cameraId = cameraId;
    }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }

    public String getLocation() {
        return location;
    }

    public void setLocation(String location) {
        this.location = location;
    }

    public String getImageUrl() {
        return imageUrl;
    }

    public void setImageUrl(String imageUrl) {
        this.imageUrl = imageUrl;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public String getIssueType() {
        return issueType;
    }

    public void setIssueType(String issueType) {
        this.issueType = issueType;
    }

    public String getClassName() {
        return className;
    }

    public void setClassName(String className) {
        this.className = className;
    }

    public Double getConfidence() {
        return confidence;
    }

    public void setConfidence(Double confidence) {
        this.confidence = confidence;
    }

    public String getSeverity() {
        return severity;
    }

    public void setSeverity(String severity) {
        this.severity = severity;
    }

    public String getAiVerdict() {
        return aiVerdict;
    }

    public void setAiVerdict(String aiVerdict) {
        this.aiVerdict = aiVerdict;
    }

    public String getAiSuggestion() {
        return aiSuggestion;
    }

    public void setAiSuggestion(String aiSuggestion) {
        this.aiSuggestion = aiSuggestion;
    }

    public String getAiRiskLevel() {
        return aiRiskLevel;
    }

    public void setAiRiskLevel(String aiRiskLevel) {
        this.aiRiskLevel = aiRiskLevel;
    }

    public String getAiReason() {
        return aiReason;
    }

    public void setAiReason(String aiReason) {
        this.aiReason = aiReason;
    }

    public String getAiCitations() {
        return aiCitations;
    }

    public void setAiCitations(String aiCitations) {
        this.aiCitations = aiCitations;
    }

    public String getAiModel() {
        return aiModel;
    }

    public void setAiModel(String aiModel) {
        this.aiModel = aiModel;
    }

    public Integer getAiLatencyMs() {
        return aiLatencyMs;
    }

    public void setAiLatencyMs(Integer aiLatencyMs) {
        this.aiLatencyMs = aiLatencyMs;
    }

    public String getAiSource() {
        return aiSource;
    }

    public void setAiSource(String aiSource) {
        this.aiSource = aiSource;
    }

    public String getAiVisualDesc() {
        return aiVisualDesc;
    }

    public void setAiVisualDesc(String aiVisualDesc) {
        this.aiVisualDesc = aiVisualDesc;
    }

    public List<String> getDetectedClasses() {
        return detectedClasses;
    }

    public void setDetectedClasses(List<String> detectedClasses) {
        this.detectedClasses = detectedClasses;
    }

    public Integer getDetectionCount() {
        return detectionCount;
    }

    public void setDetectionCount(Integer detectionCount) {
        this.detectionCount = detectionCount;
    }

    public String getReviewRemark() {
        return reviewRemark;
    }

    public void setReviewRemark(String reviewRemark) {
        this.reviewRemark = reviewRemark;
    }

    public LocalDateTime getReviewTime() {
        return reviewTime;
    }

    public void setReviewTime(LocalDateTime reviewTime) {
        this.reviewTime = reviewTime;
    }

    public Boolean getIsDemo() {
        return isDemo;
    }

    public void setIsDemo(Boolean isDemo) {
        this.isDemo = isDemo;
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

package com.luan.entity;

import com.baomidou.mybatisplus.annotation.*;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import java.time.LocalDateTime;

@TableName("detection_record")
public class DetectionRecord {

    private Long id;
    private Long userId;
    private Long cameraId;          // 关联摄像头设备(模拟/真实推流时填入, 可为空)
    private String imageUrl;
    private String taskType;
    private String modelName;
    private String modelVersion;
    private String status;
    private String riskLevel;
    private String requestId;
    private Boolean simulated;
    /** 大模型复核结论: confirm 确认 / reject 误报 / uncertain 存疑 */
    private String aiVerdict;
    /** 大模型给出的风险等级 */
    private String aiRiskLevel;
    /** 大模型研判依据 */
    private String aiReason;
    /** 大模型处置建议 */
    private String aiSuggestion;
    /** 引用的知识库规范条文 */
    private String aiCitations;
    /** 大模型名称 */
    private String aiModel;
    /** 大模型调用耗时(毫秒) */
    private Integer aiLatencyMs;
    /** 复核来源：dashscope-vl 视觉复核 / fallback 降级 */
    private String aiSource;
    /** 视觉通道留痕：大模型自述"在图里看到了什么"，证明图像确实被送入模型 */
    private String aiVisualDesc;
    /** 非持久化：本帧检出目标数。前端据它区分「零检出帧的 reject=确认无异常」与「有检出帧的 reject=判定误报」 */
    @com.baomidou.mybatisplus.annotation.TableField(exist = false)
    private Integer detailCount;
    private LocalDateTime createTime;

    @JsonSerialize(using = ToStringSerializer.class)
    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    @JsonSerialize(using = ToStringSerializer.class)
    public Long getUserId() {
        return userId;
    }

    public void setUserId(Long userId) {
        this.userId = userId;
    }

    @JsonSerialize(using = ToStringSerializer.class)
    public Long getCameraId() {
        return cameraId;
    }
    public void setCameraId(Long cameraId) {
        this.cameraId = cameraId;
    }

    public String getImageUrl() {
        return imageUrl;
    }

    public void setImageUrl(String imageUrl) {
        this.imageUrl = imageUrl;
    }

    public String getTaskType() {
        return taskType;
    }

    public void setTaskType(String taskType) {
        this.taskType = taskType;
    }

    public String getModelName() {
        return modelName;
    }

    public void setModelName(String modelName) {
        this.modelName = modelName;
    }

    public String getModelVersion() {
        return modelVersion;
    }

    public void setModelVersion(String modelVersion) {
        this.modelVersion = modelVersion;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public String getRiskLevel() {
        return riskLevel;
    }

    public void setRiskLevel(String riskLevel) {
        this.riskLevel = riskLevel;
    }

    public String getRequestId() {
        return requestId;
    }

    public void setRequestId(String requestId) {
        this.requestId = requestId;
    }

    public Boolean getSimulated() {
        return simulated;
    }

    public void setSimulated(Boolean simulated) {
        this.simulated = simulated;
    }

    public String getAiVerdict() {
        return aiVerdict;
    }

    public void setAiVerdict(String aiVerdict) {
        this.aiVerdict = aiVerdict;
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

    public String getAiSuggestion() {
        return aiSuggestion;
    }

    public void setAiSuggestion(String aiSuggestion) {
        this.aiSuggestion = aiSuggestion;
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

    public Integer getDetailCount() {
        return detailCount;
    }

    public void setDetailCount(Integer detailCount) {
        this.detailCount = detailCount;
    }

    public LocalDateTime getCreateTime() {
        return createTime;
    }

    public void setCreateTime(LocalDateTime createTime) {
        this.createTime = createTime;
    }
}

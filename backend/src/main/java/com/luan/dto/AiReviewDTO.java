package com.luan.dto;

import java.util.List;

/**
 * 大模型复核结论（双检架构第二检）
 *
 * <p>由 AI 推理服务在视觉模型(YOLO)检出后调用大语言模型生成，
 * 提供语义级研判：确认/误报/存疑 + 风险等级 + 依据 + 处置建议 + 引用条文。
 * 结论仅作辅助决策，风险等级仍以规则引擎 RiskRule 为准；
 * 两者不一致时前端标注「双检分歧」，交人工复核。</p>
 */
public class AiReviewDTO {

    /** confirm 确认真实病害 / reject 判定误报 / uncertain 信息不足需人工复核 */
    private String verdict;
    /** 大模型给出的风险等级：low / medium / critical */
    private String riskLevel;
    /** 判断依据 */
    private String reason;
    /** 处置建议 */
    private String suggestion;
    /** 引用的知识库规范条文 */
    private List<String> citations;
    /** 大模型名称 */
    private String model;
    /** 调用耗时(毫秒) */
    private Integer latencyMs;
    /** 复核来源：dashscope-vl 视觉复核 / fallback 降级 */
    private String source;
    /** 视觉通道专用：大模型自己描述的「它在图里看到了什么」，用于证明模型确实读取了图像 */
    private String visualDesc;

    public String getVerdict() {
        return verdict;
    }

    public void setVerdict(String verdict) {
        this.verdict = verdict;
    }

    public String getRiskLevel() {
        return riskLevel;
    }

    public void setRiskLevel(String riskLevel) {
        this.riskLevel = riskLevel;
    }

    public String getReason() {
        return reason;
    }

    public void setReason(String reason) {
        this.reason = reason;
    }

    public String getSuggestion() {
        return suggestion;
    }

    public void setSuggestion(String suggestion) {
        this.suggestion = suggestion;
    }

    public List<String> getCitations() {
        return citations;
    }

    public void setCitations(List<String> citations) {
        this.citations = citations;
    }

    public String getModel() {
        return model;
    }

    public void setModel(String model) {
        this.model = model;
    }

    public Integer getLatencyMs() {
        return latencyMs;
    }

    public void setLatencyMs(Integer latencyMs) {
        this.latencyMs = latencyMs;
    }

    public String getSource() {
        return source;
    }

    public void setSource(String source) {
        this.source = source;
    }

    public String getVisualDesc() {
        return visualDesc;
    }

    public void setVisualDesc(String visualDesc) {
        this.visualDesc = visualDesc;
    }
}

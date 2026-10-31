package com.luan.dto;

import java.util.List;

public class DetectResponseDTO {
    private String requestId;
    private String model;
    private String version;
    private Boolean simulated;
    private List<DetectItemDTO> results;
    /** 大模型复核结论（双检第二检） */
    private AiReviewDTO review;

    public String getRequestId() {
        return requestId;
    }

    public void setRequestId(String requestId) {
        this.requestId = requestId;
    }

    public String getModel() {
        return model;
    }

    public void setModel(String model) {
        this.model = model;
    }

    public String getVersion() {
        return version;
    }

    public void setVersion(String version) {
        this.version = version;
    }

    public Boolean getSimulated() {
        return simulated;
    }

    public void setSimulated(Boolean simulated) {
        this.simulated = simulated;
    }

    public List<DetectItemDTO> getResults() {
        return results;
    }

    public void setResults(List<DetectItemDTO> results) {
        this.results = results;
    }

    public AiReviewDTO getReview() {
        return review;
    }

    public void setReview(AiReviewDTO review) {
        this.review = review;
    }
}

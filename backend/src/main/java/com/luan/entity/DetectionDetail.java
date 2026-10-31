package com.luan.entity;

import com.baomidou.mybatisplus.annotation.*;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;
import java.time.LocalDateTime;

@TableName("detection_detail")
public class DetectionDetail {

    private Long id;
    private Long recordId;
    private String className;
    private Integer classIndex;
    private Double confidence;
    private Integer boxX1;
    private Integer boxY1;
    private Integer boxX2;
    private Integer boxY2;
    private Integer imageWidth;
    private Integer imageHeight;

    @JsonSerialize(using = ToStringSerializer.class)
    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    @JsonSerialize(using = ToStringSerializer.class)
    public Long getRecordId() {
        return recordId;
    }

    public void setRecordId(Long recordId) {
        this.recordId = recordId;
    }

    public String getClassName() {
        return className;
    }

    public void setClassName(String className) {
        this.className = className;
    }

    public Integer getClassIndex() {
        return classIndex;
    }

    public void setClassIndex(Integer classIndex) {
        this.classIndex = classIndex;
    }

    public Double getConfidence() {
        return confidence;
    }

    public void setConfidence(Double confidence) {
        this.confidence = confidence;
    }

    public Integer getBoxX1() {
        return boxX1;
    }

    public void setBoxX1(Integer boxX1) {
        this.boxX1 = boxX1;
    }

    public Integer getBoxY1() {
        return boxY1;
    }

    public void setBoxY1(Integer boxY1) {
        this.boxY1 = boxY1;
    }

    public Integer getBoxX2() {
        return boxX2;
    }

    public void setBoxX2(Integer boxX2) {
        this.boxX2 = boxX2;
    }

    public Integer getBoxY2() {
        return boxY2;
    }

    public void setBoxY2(Integer boxY2) {
        this.boxY2 = boxY2;
    }

    public Integer getImageWidth() {
        return imageWidth;
    }

    public void setImageWidth(Integer imageWidth) {
        this.imageWidth = imageWidth;
    }

    public Integer getImageHeight() {
        return imageHeight;
    }

    public void setImageHeight(Integer imageHeight) {
        this.imageHeight = imageHeight;
    }
}

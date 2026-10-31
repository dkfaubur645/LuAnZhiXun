package com.luan.dto;

import jakarta.validation.constraints.NotNull;
public class AssignDTO {
    @NotNull private Long assigneeId;
    private Integer deadlineHours;

    public Long getAssigneeId() {
        return assigneeId;
    }

    public void setAssigneeId(Long assigneeId) {
        this.assigneeId = assigneeId;
    }

    public Integer getDeadlineHours() {
        return deadlineHours;
    }

    public void setDeadlineHours(Integer deadlineHours) {
        this.deadlineHours = deadlineHours;
    }
}

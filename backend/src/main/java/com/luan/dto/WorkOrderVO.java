package com.luan.dto;

import com.luan.entity.WorkOrder;

/**
 * 工单列表视图: 附带问题与人员信息, 便于前后端直接展示。
 */
public class WorkOrderVO extends WorkOrder {

    private String issueTitle;
    private String issueLocation;
    private String issueType;
    private String className;
    private String issueImageUrl;
    private String severity;
    private String assigneeName;
    private String reviewerName;

    public String getIssueTitle() { return issueTitle; }
    public void setIssueTitle(String issueTitle) { this.issueTitle = issueTitle; }

    public String getIssueLocation() { return issueLocation; }
    public void setIssueLocation(String issueLocation) { this.issueLocation = issueLocation; }

    public String getIssueType() { return issueType; }
    public void setIssueType(String issueType) { this.issueType = issueType; }

    public String getClassName() { return className; }
    public void setClassName(String className) { this.className = className; }

    public String getIssueImageUrl() { return issueImageUrl; }
    public void setIssueImageUrl(String issueImageUrl) { this.issueImageUrl = issueImageUrl; }

    public String getSeverity() { return severity; }
    public void setSeverity(String severity) { this.severity = severity; }

    public String getAssigneeName() { return assigneeName; }
    public void setAssigneeName(String assigneeName) { this.assigneeName = assigneeName; }

    public String getReviewerName() { return reviewerName; }
    public void setReviewerName(String reviewerName) { this.reviewerName = reviewerName; }
}

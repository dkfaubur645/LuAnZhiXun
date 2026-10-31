package com.luan.entity;

import com.baomidou.mybatisplus.annotation.*;
import com.fasterxml.jackson.annotation.JsonIgnore;
import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.fasterxml.jackson.databind.annotation.JsonSerialize;
import com.fasterxml.jackson.databind.ser.std.ToStringSerializer;

import java.time.LocalDateTime;

@TableName("camera")
public class Camera {
    @TableId(type = IdType.AUTO)
    private Long id;
    private String cameraCode;          // 设备编号, 唯一, 如 CAM-001
    private String name;              // 名称, 如 "示例路K12监控"
    private String location;            // 位置描述
    private String status;            // online / offline (列表时按最近上传时间动态判定)
    private LocalDateTime lastUploadTime;
    private Long totalUploads;
    /** push=设备主动推帧, rtsp=RTSP视频流, http=HTTP图片/视频流 */
    private String connectionType;
    /** 摄像头的源地址，仅允许写入，接口列表不会返回。 */
    @JsonProperty(access = JsonProperty.Access.WRITE_ONLY)
    private String sourceUrl;
    @JsonProperty(access = JsonProperty.Access.WRITE_ONLY)
    private String sourceUsername;
    /** 仅用于接收明文密码写入，不落库、不返回。 */
    @TableField(exist = false)
    @JsonProperty(access = JsonProperty.Access.WRITE_ONLY)
    private String sourcePassword;
    @JsonIgnore
    private String sourcePasswordCipher;
    @JsonIgnore
    private String ingestTokenHash;
    /** 新建设备/轮换令牌时返回一次，之后无法再次读取。 */
    @TableField(exist = false)
    @JsonInclude(JsonInclude.Include.NON_NULL)
    private String ingestToken;
    /** 当前仅支持 damage，字段保留用于兼容已有数据库。 */
    private String detectionType;
    private Long ownerUserId;
    private LocalDateTime lastCheckTime;
    private String lastError;
    private LocalDateTime createTime;

    @JsonSerialize(using = ToStringSerializer.class)
    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }
    public String getCameraCode() { return cameraCode; }
    public void setCameraCode(String cameraCode) { this.cameraCode = cameraCode; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getLocation() { return location; }
    public void setLocation(String location) { this.location = location; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public LocalDateTime getLastUploadTime() { return lastUploadTime; }
    public void setLastUploadTime(LocalDateTime lastUploadTime) { this.lastUploadTime = lastUploadTime; }
    public Long getTotalUploads() { return totalUploads; }
    public void setTotalUploads(Long totalUploads) { this.totalUploads = totalUploads; }
    public String getConnectionType() { return connectionType; }
    public void setConnectionType(String connectionType) { this.connectionType = connectionType; }
    public String getSourceUrl() { return sourceUrl; }
    public void setSourceUrl(String sourceUrl) { this.sourceUrl = sourceUrl; }
    public String getSourceUsername() { return sourceUsername; }
    public void setSourceUsername(String sourceUsername) { this.sourceUsername = sourceUsername; }
    public String getSourcePassword() { return sourcePassword; }
    public void setSourcePassword(String sourcePassword) { this.sourcePassword = sourcePassword; }
    public String getSourcePasswordCipher() { return sourcePasswordCipher; }
    public void setSourcePasswordCipher(String sourcePasswordCipher) { this.sourcePasswordCipher = sourcePasswordCipher; }
    public String getIngestTokenHash() { return ingestTokenHash; }
    public void setIngestTokenHash(String ingestTokenHash) { this.ingestTokenHash = ingestTokenHash; }
    public String getIngestToken() { return ingestToken; }
    public void setIngestToken(String ingestToken) { this.ingestToken = ingestToken; }
    public String getDetectionType() { return detectionType; }
    public void setDetectionType(String detectionType) { this.detectionType = detectionType; }
    public Long getOwnerUserId() { return ownerUserId; }
    public void setOwnerUserId(Long ownerUserId) { this.ownerUserId = ownerUserId; }
    public LocalDateTime getLastCheckTime() { return lastCheckTime; }
    public void setLastCheckTime(LocalDateTime lastCheckTime) { this.lastCheckTime = lastCheckTime; }
    public String getLastError() { return lastError; }
    public void setLastError(String lastError) { this.lastError = lastError; }
    public LocalDateTime getCreateTime() { return createTime; }
    public void setCreateTime(LocalDateTime createTime) { this.createTime = createTime; }
}

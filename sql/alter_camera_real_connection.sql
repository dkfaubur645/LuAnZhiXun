-- 真实摄像头接入字段。已有数据库执行本文件；新库由 init.sql 直接创建。
ALTER TABLE camera
  ADD COLUMN connection_type VARCHAR(20) NOT NULL DEFAULT 'push' COMMENT 'push/rtsp/http',
  ADD COLUMN source_url VARCHAR(1000) COMMENT 'RTSP或HTTP视频源地址',
  ADD COLUMN source_username VARCHAR(100) COMMENT '视频源用户名',
  ADD COLUMN source_password_cipher VARCHAR(1000) COMMENT 'AES-GCM加密密码',
  ADD COLUMN ingest_token_hash CHAR(64) COMMENT '设备帧上传令牌SHA-256',
  ADD COLUMN detection_type VARCHAR(20) NOT NULL DEFAULT 'damage' COMMENT 'damage',
  ADD COLUMN owner_user_id BIGINT COMMENT '登记人',
  ADD COLUMN last_check_time DATETIME COMMENT '最近连通性检测时间',
  ADD COLUMN last_error VARCHAR(500) COMMENT '最近连接错误';

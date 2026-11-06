-- ============================================
-- 路安智巡 数据库初始化脚本 v1.0
-- MySQL 8.0 / utf8mb4
-- 执行: mysql -uroot -p < sql/init.sql
-- 演示账号由后端启动时自动创建 (见 DemoDataSeeder), 密码均为 Luan2026
-- ============================================
CREATE DATABASE IF NOT EXISTS luan_zhixun DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE luan_zhixun;

-- 用户表
CREATE TABLE IF NOT EXISTS `user` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `username` VARCHAR(50) NOT NULL UNIQUE COMMENT '登录名',
  `password` VARCHAR(100) NOT NULL COMMENT 'BCrypt哈希',
  `nickname` VARCHAR(50) COMMENT '昵称',
  `role` VARCHAR(20) NOT NULL DEFAULT 'user' COMMENT 'user/admin/repairer',
  `phone` VARCHAR(20),
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP
) COMMENT '用户';

-- 检测记录表
CREATE TABLE IF NOT EXISTS `detection_record` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `user_id` BIGINT NOT NULL,
  `image_url` VARCHAR(255) NOT NULL COMMENT '图片访问路径',
  `task_type` VARCHAR(20) NOT NULL COMMENT 'damage病害',
  `model_name` VARCHAR(50) COMMENT '模型名(SIM-MOCK表示模拟)',
  `model_version` VARCHAR(30),
  `status` VARCHAR(20) NOT NULL DEFAULT 'done' COMMENT 'done/failed',
  `risk_level` VARCHAR(20) COMMENT ' low/medium/high/critical',
  `request_id` VARCHAR(64) COMMENT '推理请求ID',
  `camera_id` BIGINT COMMENT '关联摄像头设备(camera.id), 可为空',
  `simulated` TINYINT(1) NOT NULL DEFAULT 0 COMMENT '1=模拟推理结果',
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY `idx_user` (`user_id`),
  KEY `idx_create` (`create_time`)
) COMMENT '检测记录';

-- 检测结果明细表
CREATE TABLE IF NOT EXISTS `detection_detail` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `record_id` BIGINT NOT NULL,
  `class_name` VARCHAR(30) NOT NULL COMMENT 'D00/D10/D20/D40',
  `class_index` INT NOT NULL,
  `confidence` DECIMAL(5,4) NOT NULL,
  `box_x1` INT, `box_y1` INT, `box_x2` INT, `box_y2` INT COMMENT '像素坐标',
  `image_width` INT, `image_height` INT,
  KEY `idx_record` (`record_id`)
) COMMENT '检测结果明细';

-- 摄像头设备表
CREATE TABLE IF NOT EXISTS `camera` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `camera_code` VARCHAR(30) NOT NULL UNIQUE COMMENT '设备编号, 如 CAM-001',
  `name` VARCHAR(80) NOT NULL COMMENT '名称',
  `location` VARCHAR(200) COMMENT '位置描述',
  `status` VARCHAR(20) NOT NULL DEFAULT 'offline' COMMENT 'online/offline',
  `connection_type` VARCHAR(20) NOT NULL DEFAULT 'push' COMMENT 'push/rtsp/http',
  `source_url` VARCHAR(1000) COMMENT 'RTSP或HTTP视频源地址',
  `source_username` VARCHAR(100) COMMENT '视频源用户名',
  `source_password_cipher` VARCHAR(1000) COMMENT 'AES-GCM加密密码',
  `ingest_token_hash` CHAR(64) COMMENT '设备帧上传令牌SHA-256',
  `detection_type` VARCHAR(20) NOT NULL DEFAULT 'damage' COMMENT 'damage',
  `owner_user_id` BIGINT COMMENT '登记人',
  `last_check_time` DATETIME COMMENT '最近连通性检测时间',
  `last_error` VARCHAR(500) COMMENT '最近连接错误',
  `last_upload_time` DATETIME COMMENT '最近上传/心跳时间',
  `total_uploads` BIGINT NOT NULL DEFAULT 0 COMMENT '累计上传次数',
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY `idx_code` (`camera_code`)
) COMMENT '监控摄像头设备';

-- 道路问题上报表
CREATE TABLE IF NOT EXISTS `road_issue` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `record_id` BIGINT COMMENT '关联检测记录, 人工直报可为空',
  `user_id` BIGINT NOT NULL COMMENT '上报人',
  `title` VARCHAR(100) NOT NULL,
  `description` TEXT,
  `location` VARCHAR(200) COMMENT '位置描述',
  `image_url` VARCHAR(255),
  `status` VARCHAR(20) NOT NULL DEFAULT 'open' COMMENT 'open/assessed/disposed/reviewing/closed',
  `is_demo` TINYINT(1) NOT NULL DEFAULT 0 COMMENT '1=初始化演示数据',
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  `update_time` DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY `idx_user` (`user_id`), KEY `idx_status` (`status`)
) COMMENT '道路问题上报';

-- 风险评估表
CREATE TABLE IF NOT EXISTS `risk_assessment` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `issue_id` BIGINT NOT NULL,
  `level` VARCHAR(20) NOT NULL COMMENT 'low/medium/high/critical',
  `score` INT NOT NULL COMMENT '0-100 业务规则得分',
  `basis` TEXT NOT NULL COMMENT '评估依据JSON, 可解释',
  `evaluator` VARCHAR(30) NOT NULL DEFAULT 'rule_v1' COMMENT '评估器标识',
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY `idx_issue` (`issue_id`)
) COMMENT '风险评估记录';

-- 工单表
CREATE TABLE IF NOT EXISTS `work_order` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `issue_id` BIGINT NOT NULL,
  `assignee_id` BIGINT COMMENT '处置人',
  `status` VARCHAR(20) NOT NULL DEFAULT 'assigned' COMMENT 'assigned/processing/disposed/closed',
  `deadline` DATETIME,
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  `update_time` DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY `idx_issue` (`issue_id`), KEY `idx_assignee` (`assignee_id`)
) COMMENT '处置工单';

-- 工单流转日志表
CREATE TABLE IF NOT EXISTS `work_order_log` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `work_order_id` BIGINT NOT NULL,
  `action` VARCHAR(30) NOT NULL COMMENT 'assign/start/complete/review_pass/review_reject',
  `from_status` VARCHAR(20), `to_status` VARCHAR(20),
  `operator_id` BIGINT NOT NULL,
  `remark` VARCHAR(500),
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY `idx_order` (`work_order_id`)
) COMMENT '工单流转日志';

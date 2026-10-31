-- ============================================
-- 摄像头模块增量脚本
-- 在已有 luan_zhixun 库上执行, 仅新建表与可空列, 不破坏现有数据
-- 用法: mysql -uroot -p luan_zhixun < sql/add_camera.sql
-- ============================================
USE luan_zhixun;

-- 摄像头设备表
CREATE TABLE IF NOT EXISTS `camera` (
  `id` BIGINT PRIMARY KEY AUTO_INCREMENT,
  `camera_code` VARCHAR(30) NOT NULL UNIQUE COMMENT '设备编号, 如 CAM-001',
  `name` VARCHAR(80) NOT NULL COMMENT '名称',
  `location` VARCHAR(200) COMMENT '位置描述',
  `status` VARCHAR(20) NOT NULL DEFAULT 'offline' COMMENT 'online/offline',
  `last_upload_time` DATETIME COMMENT '最近上传/心跳时间',
  `total_uploads` BIGINT NOT NULL DEFAULT 0 COMMENT '累计上传次数',
  `create_time` DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY `idx_code` (`camera_code`)
) COMMENT '监控摄像头设备';

-- 检测记录表补充摄像头归属字段(可空, 不影响旧数据); 已存在则跳过
SET @col_exists = (SELECT COUNT(*) FROM information_schema.COLUMNS
                   WHERE TABLE_SCHEMA='luan_zhixun' AND TABLE_NAME='detection_record' AND COLUMN_NAME='camera_id');
SET @sql = IF(@col_exists = 0,
              'ALTER TABLE detection_record ADD COLUMN camera_id BIGINT COMMENT ''关联摄像头设备(camera.id), 可为空''',
              'SELECT 1');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SELECT 'camera module schema ready' AS result;

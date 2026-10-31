
/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

CREATE DATABASE /*!32312 IF NOT EXISTS*/ `luan_zhixun` /*!40100 DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci */ /*!80016 DEFAULT ENCRYPTION='N' */;

USE `luan_zhixun`;
DROP TABLE IF EXISTS `camera`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `camera` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `camera_code` varchar(30) COLLATE utf8mb4_general_ci NOT NULL COMMENT '设备编号, 如 CAM-001',
  `name` varchar(80) COLLATE utf8mb4_general_ci NOT NULL COMMENT '名称',
  `location` varchar(200) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '位置描述',
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'offline' COMMENT 'online/offline',
  `last_upload_time` datetime DEFAULT NULL COMMENT '最近上传/心跳时间',
  `total_uploads` bigint NOT NULL DEFAULT '0' COMMENT '累计上传次数',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  `connection_type` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'push' COMMENT 'push/rtsp/http',
  `source_url` varchar(1000) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'RTSP/HTTP source',
  `source_username` varchar(100) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'source username',
  `source_password_cipher` varchar(1000) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'encrypted source password',
  `ingest_token_hash` char(64) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'camera ingest token hash',
  `detection_type` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'auto' COMMENT 'damage/snow/auto',
  `owner_user_id` bigint DEFAULT NULL COMMENT 'owner user id',
  `last_check_time` datetime DEFAULT NULL COMMENT 'last check time',
  `last_error` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'last connection error',
  PRIMARY KEY (`id`),
  UNIQUE KEY `camera_code` (`camera_code`),
  KEY `idx_code` (`camera_code`)
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='监控摄像头设备';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `detection_detail`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `detection_detail` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `record_id` bigint NOT NULL,
  `class_name` varchar(30) COLLATE utf8mb4_general_ci NOT NULL COMMENT 'D00/D10/D20/D40/snow_road',
  `class_index` int NOT NULL,
  `confidence` decimal(5,4) NOT NULL,
  `box_x1` int DEFAULT NULL,
  `box_y1` int DEFAULT NULL,
  `box_x2` int DEFAULT NULL,
  `box_y2` int DEFAULT NULL COMMENT '像素坐标',
  `image_width` int DEFAULT NULL,
  `image_height` int DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_record` (`record_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2116300373117190147 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='检测结果明细';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `detection_record`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `detection_record` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `user_id` bigint NOT NULL,
  `image_url` varchar(255) COLLATE utf8mb4_general_ci NOT NULL COMMENT '图片访问路径',
  `task_type` varchar(20) COLLATE utf8mb4_general_ci NOT NULL COMMENT 'damage病害/snow积雪',
  `model_name` varchar(50) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '模型名(SIM-MOCK表示模拟)',
  `model_version` varchar(30) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'done' COMMENT 'done/failed',
  `risk_level` varchar(20) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT ' low/medium/high/critical',
  `request_id` varchar(64) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '推理请求ID',
  `simulated` tinyint(1) NOT NULL DEFAULT '0' COMMENT '1=模拟推理结果',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  `camera_id` bigint DEFAULT NULL COMMENT '关联摄像头设备(camera.id), 可为空',
  `ai_verdict` varchar(16) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型复核结论 confirm/reject/uncertain',
  `ai_risk_level` varchar(16) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型风险等级',
  `ai_reason` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型研判依据',
  `ai_suggestion` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型处置建议',
  `ai_citations` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '引用规范条文',
  `ai_model` varchar(64) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型名称',
  `ai_latency_ms` int DEFAULT NULL COMMENT '大模型调用耗时ms',
  `ai_source` varchar(16) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'deepseek/fallback',
  `ai_visual_desc` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '视觉模型自述画面内容',
  PRIMARY KEY (`id`),
  KEY `idx_user` (`user_id`),
  KEY `idx_create` (`create_time`)
) ENGINE=InnoDB AUTO_INCREMENT=2116300373117190146 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='检测记录';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `knowledge_chunk`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `knowledge_chunk` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `document_id` bigint NOT NULL,
  `chunk_index` int NOT NULL,
  `title` varchar(300) COLLATE utf8mb4_general_ci NOT NULL,
  `keywords` varchar(1000) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `content` mediumtext COLLATE utf8mb4_general_ci NOT NULL,
  `embedding` mediumtext COLLATE utf8mb4_general_ci,
  `embedding_model` varchar(100) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `embedding_dim` int DEFAULT NULL,
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_knowledge_doc` (`document_id`)
) ENGINE=InnoDB AUTO_INCREMENT=37 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='RAG知识分块与向量';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `knowledge_document`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `knowledge_document` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `title` varchar(200) COLLATE utf8mb4_general_ci NOT NULL,
  `filename` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `source_type` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `sha256` char(64) COLLATE utf8mb4_general_ci NOT NULL,
  `raw_content` mediumtext COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'indexing',
  `chunk_count` int NOT NULL DEFAULT '0',
  `error_message` varchar(1000) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `created_by` bigint DEFAULT NULL,
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_knowledge_sha` (`sha256`)
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='RAG知识文档';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `risk_assessment`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `risk_assessment` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `issue_id` bigint NOT NULL,
  `level` varchar(20) COLLATE utf8mb4_general_ci NOT NULL COMMENT 'low/medium/high/critical',
  `score` int NOT NULL COMMENT '0-100 业务规则得分',
  `basis` text COLLATE utf8mb4_general_ci NOT NULL COMMENT '评估依据JSON, 可解释',
  `evaluator` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'rule_v1' COMMENT '评估器标识',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_issue` (`issue_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2116119896817758211 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='风险评估记录';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `road_issue`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `road_issue` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `record_id` bigint DEFAULT NULL COMMENT '关联检测记录, 人工直报可为空',
  `user_id` bigint NOT NULL COMMENT '上报人',
  `title` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `description` text COLLATE utf8mb4_general_ci,
  `location` varchar(200) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '位置描述',
  `image_url` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'open' COMMENT 'open/assessed/disposed/reviewing/closed',
  `is_demo` tinyint(1) NOT NULL DEFAULT '0' COMMENT '1=初始化演示数据',
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `issue_type` varchar(20) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'damage 病害 / snow 积雪',
  `class_name` varchar(32) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '病害类别原代号',
  `camera_id` bigint DEFAULT NULL COMMENT '来源摄像头',
  `confidence` double DEFAULT NULL COMMENT '最高置信度',
  `severity` varchar(20) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '风险等级',
  `review_remark` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '人工审核意见',
  `review_time` datetime DEFAULT NULL COMMENT '人工审核时间',
  `ai_verdict` varchar(16) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型复核结论',
  `ai_suggestion` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型处置建议',
  `ai_risk_level` varchar(16) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型风险等级',
  `ai_reason` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型研判依据',
  `ai_citations` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '引用规范条文',
  `ai_model` varchar(64) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '大模型名称',
  `ai_latency_ms` int DEFAULT NULL COMMENT '大模型调用耗时ms',
  `ai_source` varchar(16) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT 'deepseek/fallback',
  `ai_visual_desc` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '视觉模型自述画面内容',
  PRIMARY KEY (`id`),
  KEY `idx_user` (`user_id`),
  KEY `idx_status` (`status`)
) ENGINE=InnoDB AUTO_INCREMENT=2116301128477786115 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='道路问题上报';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `user`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `user` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `username` varchar(50) COLLATE utf8mb4_general_ci NOT NULL COMMENT '登录名',
  `password` varchar(100) COLLATE utf8mb4_general_ci NOT NULL COMMENT 'BCrypt哈希',
  `nickname` varchar(50) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '昵称',
  `role` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'user' COMMENT 'user/admin/repairer',
  `phone` varchar(20) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `username` (`username`)
) ENGINE=InnoDB AUTO_INCREMENT=2115027914410987526 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='用户';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `work_order`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `work_order` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `issue_id` bigint NOT NULL,
  `assignee_id` bigint DEFAULT NULL COMMENT '处置人',
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'assigned' COMMENT 'assigned/processing/disposed/closed',
  `deadline` datetime DEFAULT NULL,
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  `update_time` datetime DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `repair_image_url` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '维修后照片',
  `repair_remark` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '维修说明',
  `repair_time` datetime DEFAULT NULL COMMENT '维修提交时间',
  `ai_status` varchar(20) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '模型审核 pending/pass/reject',
  `ai_confidence` double DEFAULT NULL COMMENT '模型复核最高置信度',
  `ai_basis` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '模型审核依据',
  `ai_time` datetime DEFAULT NULL COMMENT '模型审核时间',
  `manual_status` varchar(20) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '人工复检 pending/pass/reject',
  `manual_remark` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '人工复检意见',
  `manual_reviewer` bigint DEFAULT NULL COMMENT '复检人',
  `manual_time` datetime DEFAULT NULL COMMENT '人工复检时间',
  `finish_time` datetime DEFAULT NULL COMMENT '工单终止时间',
  PRIMARY KEY (`id`),
  KEY `idx_issue` (`issue_id`),
  KEY `idx_assignee` (`assignee_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2116300792425955330 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='处置工单';
/*!40101 SET character_set_client = @saved_cs_client */;
DROP TABLE IF EXISTS `work_order_log`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `work_order_log` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `work_order_id` bigint NOT NULL,
  `action` varchar(30) COLLATE utf8mb4_general_ci NOT NULL COMMENT 'assign/start/complete/review_pass/review_reject',
  `from_status` varchar(20) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `to_status` varchar(20) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `operator_id` bigint NOT NULL,
  `remark` varchar(500) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `create_time` datetime DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_order` (`work_order_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2116300792425955331 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='工单流转日志';
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;


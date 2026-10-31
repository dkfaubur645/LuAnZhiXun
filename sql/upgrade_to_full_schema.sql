-- 路安智巡：旧数据库升级到当前完整表结构
-- 可重复执行；只添加缺失字段，不删除、不修改已有数据。
USE luan_zhixun;

DELIMITER $$

DROP PROCEDURE IF EXISTS luan_add_column_if_missing$$
CREATE PROCEDURE luan_add_column_if_missing(
    IN p_table VARCHAR(64),
    IN p_column VARCHAR(64),
    IN p_definition TEXT
)
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = p_table
          AND COLUMN_NAME = p_column
    ) THEN
        SET @luan_ddl = CONCAT(
            'ALTER TABLE `', p_table, '` ADD COLUMN `', p_column, '` ', p_definition
        );
        PREPARE luan_stmt FROM @luan_ddl;
        EXECUTE luan_stmt;
        DEALLOCATE PREPARE luan_stmt;
    END IF;
END$$

DELIMITER ;

CALL luan_add_column_if_missing('road_issue', 'issue_type', 'VARCHAR(20) NULL');
CALL luan_add_column_if_missing('road_issue', 'class_name', 'VARCHAR(32) NULL');
CALL luan_add_column_if_missing('road_issue', 'camera_id', 'BIGINT NULL');
CALL luan_add_column_if_missing('road_issue', 'confidence', 'DOUBLE NULL');
CALL luan_add_column_if_missing('road_issue', 'severity', 'VARCHAR(20) NULL');
CALL luan_add_column_if_missing('road_issue', 'review_remark', 'VARCHAR(500) NULL');
CALL luan_add_column_if_missing('road_issue', 'review_time', 'DATETIME NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_verdict', 'VARCHAR(16) NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_suggestion', 'VARCHAR(500) NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_risk_level', 'VARCHAR(16) NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_reason', 'VARCHAR(500) NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_citations', 'VARCHAR(500) NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_model', 'VARCHAR(64) NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_latency_ms', 'INT NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_source', 'VARCHAR(16) NULL');
CALL luan_add_column_if_missing('road_issue', 'ai_visual_desc', 'VARCHAR(255) NULL');

CALL luan_add_column_if_missing('work_order', 'repair_image_url', 'VARCHAR(255) NULL');
CALL luan_add_column_if_missing('work_order', 'repair_remark', 'VARCHAR(500) NULL');
CALL luan_add_column_if_missing('work_order', 'repair_time', 'DATETIME NULL');
CALL luan_add_column_if_missing('work_order', 'ai_status', 'VARCHAR(20) NULL');
CALL luan_add_column_if_missing('work_order', 'ai_confidence', 'DOUBLE NULL');
CALL luan_add_column_if_missing('work_order', 'ai_basis', 'VARCHAR(500) NULL');
CALL luan_add_column_if_missing('work_order', 'ai_time', 'DATETIME NULL');
CALL luan_add_column_if_missing('work_order', 'manual_status', 'VARCHAR(20) NULL');
CALL luan_add_column_if_missing('work_order', 'manual_remark', 'VARCHAR(500) NULL');
CALL luan_add_column_if_missing('work_order', 'manual_reviewer', 'BIGINT NULL');
CALL luan_add_column_if_missing('work_order', 'manual_time', 'DATETIME NULL');
CALL luan_add_column_if_missing('work_order', 'finish_time', 'DATETIME NULL');

DROP PROCEDURE IF EXISTS luan_add_column_if_missing;

SELECT '路安智巡数据库表结构升级完成' AS result;

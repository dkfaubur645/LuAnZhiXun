-- 路安智巡：清空检测、风险、工单和治理流转数据
-- 保留：user、camera、knowledge_document、knowledge_chunk
USE luan_zhixun;

START TRANSACTION;

-- 先清空依赖数据，再清空主表。
DELETE FROM work_order_log;
DELETE FROM work_order;
DELETE FROM risk_assessment;
DELETE FROM road_issue;
DELETE FROM detection_detail;
DELETE FROM detection_record;

-- 保留摄像头设备，但重置运行统计。
UPDATE camera
SET status = 'offline',
    last_upload_time = NULL,
    total_uploads = 0,
    last_check_time = NULL,
    last_error = NULL;

COMMIT;

-- 重置检测业务表的自增编号。该操作会隐式提交，放在事务之后。
ALTER TABLE work_order_log AUTO_INCREMENT = 1;
ALTER TABLE work_order AUTO_INCREMENT = 1;
ALTER TABLE risk_assessment AUTO_INCREMENT = 1;
ALTER TABLE road_issue AUTO_INCREMENT = 1;
ALTER TABLE detection_detail AUTO_INCREMENT = 1;
ALTER TABLE detection_record AUTO_INCREMENT = 1;

SELECT '检测与治理数据已清空' AS result;

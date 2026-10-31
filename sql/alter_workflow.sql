-- -------------------------------------------------------------
-- 闭环流转升级: 检测 -> 问题 -> 派单 -> 维修 -> AI审核 -> 人工复检 -> 终止
-- 幂等由 _apply_workflow.py 检查列存在性后逐条执行
-- -------------------------------------------------------------

-- 1) 问题表: 增加分类与去重键(同摄像头+同病害类别未闭环不重复生成)
ALTER TABLE road_issue
  ADD COLUMN issue_type   VARCHAR(20)  COMMENT 'damage 病害',
  ADD COLUMN class_name   VARCHAR(32)  COMMENT '病害类别原代号, 如 D40',
  ADD COLUMN camera_id    BIGINT       COMMENT '来源摄像头, 去重键之一',
  ADD COLUMN confidence   DOUBLE       COMMENT '生成该问题时的最高置信度',
  ADD COLUMN severity     VARCHAR(20)  COMMENT '冗余风险等级, 便于列表展示';

-- 2) 工单表: 维修证据 + 模型审核 + 人工复检 + 终止时间
ALTER TABLE work_order
  ADD COLUMN repair_image_url VARCHAR(255) COMMENT '维修完成后上传的现场照片',
  ADD COLUMN repair_remark    VARCHAR(500) COMMENT '维修说明',
  ADD COLUMN repair_time      DATETIME     COMMENT '维修提交时间',
  ADD COLUMN ai_status        VARCHAR(20)  COMMENT '模型审核: pending/pass/reject',
  ADD COLUMN ai_confidence    DOUBLE       COMMENT '模型复核时检出的最高置信度',
  ADD COLUMN ai_basis         VARCHAR(500) COMMENT '模型审核依据, 如 未检出残留病害',
  ADD COLUMN ai_time          DATETIME     COMMENT '模型审核时间',
  ADD COLUMN manual_status    VARCHAR(20)  COMMENT '人工复检: pending/pass/reject',
  ADD COLUMN manual_remark    VARCHAR(500) COMMENT '人工复检意见',
  ADD COLUMN manual_reviewer  BIGINT       COMMENT '复检人 user.id',
  ADD COLUMN manual_time      DATETIME     COMMENT '人工复检时间',
  ADD COLUMN finish_time      DATETIME     COMMENT '工单终止时间';

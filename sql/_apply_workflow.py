# -*- coding: utf-8 -*-
"""幂等应用闭环流转所需的新列(不破坏现有数据)。"""
import pymysql

HOST, USER, PASS = "localhost", "root", "123456"
DB = "luan_zhixun"

COLS = {
    "road_issue": [
        ("issue_type", "VARCHAR(20) COMMENT 'damage 病害'"),
        ("class_name", "VARCHAR(32) COMMENT '病害类别原代号'"),
        ("camera_id", "BIGINT COMMENT '来源摄像头'"),
        ("confidence", "DOUBLE COMMENT '最高置信度'"),
        ("severity", "VARCHAR(20) COMMENT '风险等级'"),
    ],
    "work_order": [
        ("repair_image_url", "VARCHAR(255) COMMENT '维修后照片'"),
        ("repair_remark", "VARCHAR(500) COMMENT '维修说明'"),
        ("repair_time", "DATETIME COMMENT '维修提交时间'"),
        ("ai_status", "VARCHAR(20) COMMENT '模型审核 pending/pass/reject'"),
        ("ai_confidence", "DOUBLE COMMENT '模型复核最高置信度'"),
        ("ai_basis", "VARCHAR(500) COMMENT '模型审核依据'"),
        ("ai_time", "DATETIME COMMENT '模型审核时间'"),
        ("manual_status", "VARCHAR(20) COMMENT '人工复检 pending/pass/reject'"),
        ("manual_remark", "VARCHAR(500) COMMENT '人工复检意见'"),
        ("manual_reviewer", "BIGINT COMMENT '复检人'"),
        ("manual_time", "DATETIME COMMENT '人工复检时间'"),
        ("finish_time", "DATETIME COMMENT '工单终止时间'"),
    ],
}

conn = pymysql.connect(host=HOST, user=USER, password=PASS, database=DB, autocommit=True)
cur = conn.cursor()
for table, cols in COLS.items():
    for name, ddl in cols:
        cur.execute("""SELECT COUNT(*) FROM information_schema.COLUMNS
                       WHERE TABLE_SCHEMA=%s AND TABLE_NAME=%s AND COLUMN_NAME=%s""",
                    (DB, table, name))
        if cur.fetchone()[0]:
            print(f"[SKIP] {table}.{name} 已存在")
            continue
        cur.execute(f"ALTER TABLE {table} ADD COLUMN {name} {ddl}")
        print(f"[OK] {table}.{name} 已添加")
cur.close()
conn.close()
print(">>> 闭环流转 schema 应用完成")

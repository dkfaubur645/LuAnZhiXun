# -*- coding: utf-8 -*-
"""一次性把摄像头模块 schema 应用到已有 luan_zhixun 库(不破坏现有数据)。"""
import pymysql

HOST, USER, PASS = "localhost", "root", "123456"
DB = "luan_zhixun"

conn = pymysql.connect(host=HOST, user=USER, password=PASS, database=DB, autocommit=True)
cur = conn.cursor()

cur.execute("""CREATE TABLE IF NOT EXISTS camera (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  camera_code VARCHAR(30) NOT NULL UNIQUE COMMENT '设备编号, 如 CAM-001',
  name VARCHAR(80) NOT NULL COMMENT '名称',
  location VARCHAR(200) COMMENT '位置描述',
  status VARCHAR(20) NOT NULL DEFAULT 'offline' COMMENT 'online/offline',
  last_upload_time DATETIME COMMENT '最近上传/心跳时间',
  total_uploads BIGINT NOT NULL DEFAULT 0 COMMENT '累计上传次数',
  create_time DATETIME DEFAULT CURRENT_TIMESTAMP,
  KEY idx_code (camera_code)
) COMMENT='监控摄像头设备'""")
print("[OK] camera 表已就绪(若已存在则跳过)")

cur.execute("""SELECT COUNT(*) FROM information_schema.COLUMNS
               WHERE TABLE_SCHEMA=%s AND TABLE_NAME='detection_record' AND COLUMN_NAME='camera_id'""", (DB,))
exists = cur.fetchone()[0]
if not exists:
    cur.execute("ALTER TABLE detection_record ADD COLUMN camera_id BIGINT COMMENT '关联摄像头设备(camera.id), 可为空'")
    print("[OK] 已为 detection_record 添加 camera_id 列")
else:
    print("[INFO] detection_record.camera_id 列已存在, 跳过")

cur.close()
conn.close()
print(">>> 摄像头模块 schema 应用完成")

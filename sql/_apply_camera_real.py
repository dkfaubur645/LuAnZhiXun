# -*- coding: utf-8 -*-
"""幂等添加真实摄像头接入字段。"""
import os
import pymysql

HOST = os.getenv("DB_HOST", "127.0.0.1")
USER = os.getenv("DB_USER", "root")
PASSWORD = os.getenv("DB_PASSWORD", "123456")
DATABASE = os.getenv("DB_NAME", "luan_zhixun")

COLUMNS = [
    ("connection_type", "VARCHAR(20) NOT NULL DEFAULT 'push' COMMENT 'push/rtsp/http'"),
    ("source_url", "VARCHAR(1000) COMMENT 'RTSP/HTTP source'"),
    ("source_username", "VARCHAR(100) COMMENT 'source username'"),
    ("source_password_cipher", "VARCHAR(1000) COMMENT 'encrypted source password'"),
    ("ingest_token_hash", "CHAR(64) COMMENT 'camera ingest token hash'"),
    ("detection_type", "VARCHAR(20) NOT NULL DEFAULT 'damage' COMMENT 'damage'"),
    ("owner_user_id", "BIGINT COMMENT 'owner user id'"),
    ("last_check_time", "DATETIME COMMENT 'last check time'"),
    ("last_error", "VARCHAR(500) COMMENT 'last connection error'"),
]

conn = pymysql.connect(host=HOST, user=USER, password=PASSWORD,
                       database=DATABASE, charset="utf8mb4", autocommit=True)
try:
    with conn.cursor() as cur:
        for name, ddl in COLUMNS:
            cur.execute("""SELECT COUNT(*) FROM information_schema.COLUMNS
                           WHERE TABLE_SCHEMA=%s AND TABLE_NAME='camera' AND COLUMN_NAME=%s""",
                        (DATABASE, name))
            if cur.fetchone()[0]:
                print(f"[SKIP] camera.{name}")
                continue
            cur.execute(f"ALTER TABLE camera ADD COLUMN {name} {ddl}")
            print(f"[OK] camera.{name}")
finally:
    conn.close()

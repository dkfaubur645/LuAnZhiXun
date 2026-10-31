# -*- coding: utf-8 -*-
"""创建 RAG 文档与分块表。"""
import os
import pymysql

conn = pymysql.connect(
    host=os.getenv("DB_HOST", "127.0.0.1"),
    user=os.getenv("DB_USER", "root"),
    password=os.getenv("DB_PASSWORD", "123456"),
    database=os.getenv("DB_NAME", "luan_zhixun"),
    charset="utf8mb4", autocommit=True,
)
try:
    with open(os.path.join(os.path.dirname(__file__), "rag.sql"), encoding="utf-8") as f:
        sql = f.read()
    with conn.cursor() as cur:
        for statement in sql.split(";"):
            if statement.strip():
                cur.execute(statement)
    print("RAG tables ready")
finally:
    conn.close()

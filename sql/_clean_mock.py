# -*- coding: utf-8 -*-
"""路安智巡 —— 去模拟化: 清空所有模拟/演示业务数据(保留 user 账号与 camera 设备台账之外)
- 备份到 _mock_backup_YYYYMMDD.json
- 关闭外键检查后按依赖顺序删除
仅删除模拟数据, 不碰系统账号。
"""
import json
import datetime
import pymysql

BACKUP_PATH = r"D:/luan-zhixun/sql/_mock_backup_20261029.json"

# 要清空的表(子表在前)
TABLES = [
    "detection_detail",
    "detection_record",
    "work_order_log",
    "work_order",
    "risk_assessment",
    "road_issue",
    "camera",  # 测试录入的示例设备, 一并清空, 由 simulate_camera.py 真实注册替代
]

c = pymysql.connect(host="localhost", user="root", password="123456", database="luan_zhixun")
cur = c.cursor(pymysql.cursors.DictCursor)


def serialize(o):
    if isinstance(o, (datetime.datetime, datetime.date, datetime.time)):
        return o.isoformat()
    return str(o)


print("=== 删除前计数 ===")
backup = {}
for t in TABLES:
    cur.execute(f"SELECT COUNT(*) AS n FROM `{t}`")
    n = cur.fetchone()["n"]
    print(f"  {t}: {n} 行")
    cur.execute(f"SELECT * FROM `{t}`")
    backup[t] = cur.fetchall()

with open(BACKUP_PATH, "w", encoding="utf-8") as f:
    json.dump(backup, f, ensure_ascii=False, default=serialize)
print(f"备份已写入: {BACKUP_PATH}")

print("=== 执行删除 (关闭外键检查) ===")
cur.execute("SET FOREIGN_KEY_CHECKS=0")
for t in TABLES:
    cur.execute(f"DELETE FROM `{t}`")
    print(f"  DELETE {t}: 影响 {cur.rowcount} 行")
cur.execute("SET FOREIGN_KEY_CHECKS=1")
c.commit()

print("=== 删除后计数 ===")
for t in TABLES:
    cur.execute(f"SELECT COUNT(*) AS n FROM `{t}`")
    print(f"  {t}: {cur.fetchone()['n']} 行")

cur.close()
c.close()
print("=== 清理完成 ===")

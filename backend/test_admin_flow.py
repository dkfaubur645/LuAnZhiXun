"""管理后台端到端接口验证：逐步复现 index.html 里每个按钮会发出的请求。"""
import json
import urllib.request
import urllib.error

BASE = "http://localhost:8081"
PWD = "\u004cuan2026"
results = []


def call(method, path, payload=None, token=None):
    data = json.dumps(payload).encode() if payload is not None else None
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode())


def check(name, cond, detail=""):
    results.append((name, bool(cond), detail))
    print(("PASS " if cond else "FAIL ") + name + ("  | " + detail if detail else ""))


# 1. 登录（后台登录按钮）
st, body = call("POST", "/api/auth/login", {"username": "admin", "password": PWD})
admin = body.get("data") or {}
check("管理员登录", st == 200 and body.get("code") == 0 and admin.get("token"), "role=" + str((admin.get("user") or {}).get("role")))
atok = admin.get("token")

# 2. 总览（看板四张卡 + 四张图）
st, body = call("GET", "/api/stats/overview", token=atok)
ov = body.get("data") or {}
check("运行总览统计", st == 200 and "totalRecords" in ov,
      "记录=%s 问题=%s 工单=%s 用户=%s 类别=%s" % (ov.get("totalRecords"), ov.get("totalIssues"),
                                                ov.get("totalOrders"), ov.get("totalUsers"), ov.get("boxesByClass")))

# 3. 处置人员下拉（派单窗口）
st, body = call("GET", "/api/users?role=repairer", token=atok)
users = body.get("data") or []
check("处置人员列表", st == 200 and len(users) > 0,
      "; ".join(u.get("nickname", "") + "/id=" + str(u.get("id")) for u in users))
check("用户列表不含密码", all(not u.get("password") for u in users), "password 字段均为空")
repairer_id = users[0]["id"] if users else None

# 4. 普通用户上报一个问题（模拟鸿蒙端上报）
st, body = call("POST", "/api/auth/login", {"username": "user1", "password": PWD})
utok = (body.get("data") or {}).get("token")
check("普通用户登录", st == 200 and utok is not None)

st, body = call("POST", "/api/issues", {
    "title": "管理后台联调-坑洞待处置",
    "description": "接口联调创建的问题，用于验证评估-派单-处置-复核闭环",
    "location": "中山路与人民路交叉口东 50 米"
}, token=utok)
issue = body.get("data") or {}
issue_id = issue.get("id")
check("用户上报问题", st == 200 and issue.get("status") == "open", "issue_id=%s" % issue_id)

# 5. 问题列表（带状态筛选）
st, body = call("GET", "/api/issues?page=1&size=50&status=open", token=atok)
page = body.get("data") or {}
found = [r for r in (page.get("records") or []) if r.get("id") == issue_id]
check("问题列表筛选 open", st == 200 and len(found) == 1, "total=%s" % page.get("total"))

# 6. 风险评估按钮
st, body = call("POST", "/api/issues/%s/assess" % issue_id, {}, token=atok)
asmt = body.get("data") or {}
check("风险评估", st == 200 and asmt.get("level") in ("low", "medium", "high", "critical"),
      "level=%s score=%s" % (asmt.get("level"), asmt.get("score")))
check("评估依据可追溯", bool(asmt.get("basis")) and "rule" in str(asmt.get("basis")), str(asmt.get("basis"))[:70])

# 7. 详情弹窗
st, body = call("GET", "/api/issues/%s" % issue_id, token=atok)
d = body.get("data") or {}
check("问题详情含评估", st == 200 and d.get("assessment") is not None,
      "status=%s level=%s" % ((d.get("issue") or {}).get("status"), (d.get("assessment") or {}).get("level")))

# 8. 派单
st, body = call("POST", "/api/issues/%s/order" % issue_id, {"assigneeId": repairer_id, "deadlineHours": 48}, token=atok)
order = body.get("data") or {}
order_id = order.get("id")
check("派单创建工单", st == 200 and order.get("status") == "assigned", "order_id=%s" % order_id)

# 9. 重复派单应被拒绝
st, body = call("POST", "/api/issues/%s/order" % issue_id, {"assigneeId": repairer_id}, token=atok)
check("重复派单被拒", body.get("code") != 0, "msg=" + str(body.get("msg")))

# 10. 工单列表 + 详情
st, body = call("GET", "/api/orders?page=1&size=50", token=atok)
orders = (body.get("data") or {}).get("records") or []
check("工单列表", st == 200 and any(o.get("id") == order_id for o in orders), "共 %d 条" % len(orders))

st, body = call("GET", "/api/orders/%s" % order_id, token=atok)
logs = (body.get("data") or {}).get("logs") or []
check("工单流转记录", st == 200 and len(logs) >= 1, "日志 %d 条，首条=%s" % (len(logs), logs[0].get("action") if logs else "-"))

# 11. 受理 -> 处置完成 -> 复核关闭
st, body = call("POST", "/api/orders/%s/start" % order_id, {}, token=atok)
check("受理工单 assigned->processing", (body.get("data") or {}).get("status") == "processing")

st, body = call("POST", "/api/orders/%s/complete" % order_id, {"remark": "已用沥青冷补料填补并压实"}, token=atok)
check("处置完成 processing->disposed", (body.get("data") or {}).get("status") == "disposed")

# 12. 未复核前重复完成应被拒绝（状态机校验）
st, body = call("POST", "/api/orders/%s/complete" % order_id, {"remark": "重复提交"}, token=atok)
check("非法状态流转被拒", body.get("code") != 0, "msg=" + str(body.get("msg")))

st, body = call("POST", "/api/orders/%s/review" % order_id, {"pass": True, "remark": "现场复核合格"}, token=atok)
check("复核通过 disposed->closed", (body.get("data") or {}).get("status") == "closed")

# 13. 问题状态随复核闭环
st, body = call("GET", "/api/issues/%s" % issue_id, token=atok)
check("问题同步关闭", ((body.get("data") or {}).get("issue") or {}).get("status") == "closed",
      "issue.status=" + str(((body.get("data") or {}).get("issue") or {}).get("status")))

# 14. 检测记录列表 + 带框详情
st, body = call("GET", "/api/detect?page=1&size=30", token=atok)
recs = (body.get("data") or {}).get("records") or []
check("检测记录列表", st == 200 and len(recs) > 0, "共 %d 条" % len(recs))
if recs:
    rid = recs[0]["id"]
    st, body = call("GET", "/api/detect/%s" % rid, token=atok)
    det = body.get("data") or {}
    check("检测记录详情含目标框", st == 200 and det.get("record") is not None,
          "框数=%d" % len(det.get("details") or []))

# 15. 统计已随闭环更新
st, body = call("GET", "/api/stats/overview", token=atok)
ov2 = body.get("data") or {}
check("统计随业务更新", ov2.get("totalIssues", 0) == ov.get("totalIssues", 0) + 1,
      "问题数 %s -> %s" % (ov.get("totalIssues"), ov2.get("totalIssues")))

# 16. 权限校验：普通用户访问用户列表应 403
st, body = call("GET", "/api/users?role=repairer", token=utok)
check("非管理员被拒(403)", body.get("code") == 403, "code=" + str(body.get("code")))

ok = sum(1 for _, c, _ in results if c)
print("\n=== 结果：%d/%d 通过 ===" % (ok, len(results)))
if ok != len(results):
    raise SystemExit(1)

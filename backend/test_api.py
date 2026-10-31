# -*- coding: utf-8 -*-
"""路安智巡 后端 API 全流程验证脚本（真实 HTTP 请求）"""
import json, os, urllib.request, uuid, glob, sys

BASE = 'http://localhost:8081'
LOG = []


def call(method, path, token=None, body=None, files=None, expect=None):
    url = BASE + path
    headers = {}
    data = None
    if files:
        boundary = '----luan' + uuid.uuid4().hex
        parts = []
        for name, (fn, content, ctype) in files.items():
            parts.append(f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"; filename="{fn}"\r\n'
                         f'Content-Type: {ctype}\r\n\r\n'.encode() + content + b'\r\n')
        for k, v in (body or {}).items():
            parts.append(f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode())
        parts.append(f'--{boundary}--\r\n'.encode())
        data = b''.join(parts)
        headers['Content-Type'] = f'multipart/form-data; boundary={boundary}'
    elif body is not None:
        data = json.dumps(body).encode()
        headers['Content-Type'] = 'application/json'
    if token:
        headers['Authorization'] = 'Bearer ' + token
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            resp = json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        resp = json.loads(e.read().decode())
    print(f'{method} {path} -> code={resp.get("code")} msg={resp.get("msg")}')
    LOG.append({'method': method, 'path': path, 'code': resp.get('code'), 'msg': resp.get('msg')})
    if expect is not None and resp.get('code') != expect:
        print(f'!! 期望 code={expect} 实际 {resp.get("code")}：{resp.get("msg")}')
        sys.exit(1)
    return resp


def login(u, p):
    return call('POST', '/api/auth/login', body={'username': u, 'password': p}, expect=0)['data']


print('=== 1. 三个角色登录 ===')
admin = login('admin', 'Luan2026')
repairer = login('repairer', 'Luan2026')
user1 = login('user1', 'Luan2026')
print(f'admin={admin["userId"]} repairer={repairer["userId"]} user1={user1["userId"]}')

img = sorted(glob.glob('D:/RDD2022/raw/train/Czech/images/*.jpg'))[0]
print(f'\n=== 2. 上传图片检测（当前 ai.mode=sim，返回标记 SIM-MOCK）=== 图片={os.path.basename(img)}')
with open(img, 'rb') as f:
    rec = call('POST', '/api/detect', token=user1['token'],
               files={'file': (os.path.basename(img), f.read(), 'image/jpeg')},
               expect=0)['data']
print(f'   recordId={rec["id"]} model={rec["modelName"]} simulated={rec["simulated"]} risk={rec["riskLevel"]}')

print('\n=== 3. 检测详情（读库）===')
detail = call('GET', f'/api/detect/{rec["id"]}', token=user1['token'], expect=0)['data']
for d in detail['details']:
    print(f'   {d["className"]} conf={d["confidence"]} box=({d["boxX1"]},{d["boxY1"]},{d["boxX2"]},{d["boxY2"]})')

print('\n=== 4. 上报道路问题（关联检测记录）===')
issue = call('POST', '/api/issues', token=user1['token'],
             body={'recordId': rec['id'], 'title': '测试路 K1+200 发现坑洞',
                   'description': '接口自动化测试创建', 'location': '测试路 K1+200'}, expect=0)['data']
print(f'   issueId={issue["id"]} status={issue["status"]}')

print('\n=== 5. 风险评估（业务规则 rule_v1）===')
ass = call('POST', f'/api/issues/{issue["id"]}/assess', token=admin['token'], expect=0)['data']
print(f'   level={ass["level"]} score={ass["score"]} evaluator={ass["evaluator"]}')
print(f'   basis={ass["basis"][:120]}...')

print('\n=== 6. 派单（admin -> repairer）===')
order = call('POST', f'/api/issues/{issue["id"]}/order', token=admin['token'],
             body={'assigneeId': repairer['userId'], 'deadlineHours': 48}, expect=0)['data']
print(f'   orderId={order["id"]} status={order["status"]} deadline={order["deadline"]}')

print('\n=== 7. 非法状态流转校验（应被拒绝）===')
call('POST', f'/api/orders/{order["id"]}/review', token=admin['token'],
     body={'pass': True}, expect=400)
call('POST', f'/api/orders/{order["id"]}/review', token=repairer['token'],
     body={'pass': True}, expect=403)

print('\n=== 8. 处置员受理 -> 处置完成 ===')
call('POST', f'/api/orders/{order["id"]}/start', token=repairer['token'], expect=0)
call('POST', f'/api/orders/{order["id"]}/complete', token=repairer['token'],
     body={'remark': '已用冷补料填平坑洞并压实'}, expect=0)

print('\n=== 9. 管理员复核通过 ===')
call('POST', f'/api/orders/{order["id"]}/review', token=admin['token'],
     body={'pass': True, 'remark': '现场照片符合要求, 通过'}, expect=0)

print('\n=== 10. 工单流转日志（读库）===')
logs = call('GET', f'/api/orders/{order["id"]}', token=admin['token'], expect=0)['data']['logs']
for l in logs:
    print(f'   {l["action"]}: {l["fromStatus"]} -> {l["toStatus"]} by {l["operatorId"]} | {l["remark"] or ""}')

print('\n=== 11. 统计（真实数据库聚合）===')
st = call('GET', '/api/stats/overview', token=admin['token'], expect=0)['data']
print(f'   {json.dumps(st, ensure_ascii=False)}')

print('\n=== 12. 无 token 访问（应 401）===')
call('GET', '/api/detect', expect=401)

print('\n全部断言通过 ✅')

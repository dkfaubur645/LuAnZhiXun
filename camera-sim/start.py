# -*- coding: utf-8 -*-
"""
路安智巡 —— 模拟摄像头 · 一键启动

双击本文件即可：启动本地面板服务并自动打开浏览器。

说明：
    直接用浏览器打开 index.html 时，file:// 的来源被视为 null，跨域请求会被拦截。
    故用本脚本起一个本地 HTTP 服务托管面板，规避该限制。

    关闭本窗口即停止服务。若浏览器没有自动弹出，按提示手动访问面板地址即可。
"""
import os
import sys
import socket
import webbrowser
import threading
import traceback
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("CAM_SIM_PORT", "8899"))
HERE = os.path.dirname(os.path.abspath(__file__))


def say(msg=""):
    """立即输出，避免管道缓冲导致看不到任何提示"""
    try:
        print(msg, flush=True)
    except Exception:
        pass


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        super().__init__(*a, directory=HERE, **kw)

    def log_message(self, fmt, *args):
        pass


def lan_ip():
    """取本机局域网 IP，供手机/鸿蒙端访问同一后端时参考"""
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        return s.getsockname()[0]
    except Exception:
        return "127.0.0.1"
    finally:
        s.close()


def port_in_use(port):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.settimeout(0.4)
        return s.connect_ex(("127.0.0.1", port)) == 0


def open_browser(url):
    ok = False
    try:
        ok = bool(webbrowser.open(url))
    except Exception as e:
        say("  浏览器自动打开失败: %s" % e)
    if not ok:
        try:
            os.startfile(url)
            ok = True
            say("  已通过系统关联方式打开面板。")
        except Exception as e:
            say("  无法自动打开浏览器: %s" % e)
    return ok


def main():
    url = "http://127.0.0.1:%d/index.html" % PORT

    say("=" * 56)
    say("  路安智巡 · 模拟摄像头")
    say("=" * 56)
    say("  面板地址 : %s" % url)
    say("  面板目录 : %s" % HERE)
    say("  后端默认 : http://%s:8081  (可在面板中修改)" % lan_ip())
    say("=" * 56)

    if not os.path.isfile(os.path.join(HERE, "index.html")):
        say("")
        say("  [错误] 同目录下找不到 index.html：%s" % HERE)
        pause()
        return

    if port_in_use(PORT):
        say("  端口 %d 已有服务在跑，直接打开面板…" % PORT)
        say("")
        open_browser(url)
        pause()
        return

    os.chdir(HERE)
    try:
        httpd = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    except Exception:
        say("")
        say("  [错误] 服务启动失败：")
        for line in traceback.format_exc().strip().split("\n"):
            say("    " + line)
        pause()
        return

    say("  服务已启动，正在打开浏览器…")
    say("  若浏览器未自动弹出，请手动访问上面的面板地址。")
    say("  关闭本窗口即停止服务。")
    say("")

    threading.Timer(0.8, lambda: open_browser(url)).start()
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        say("\n已停止服务。")
    finally:
        pause()


def pause():
    """双击启动时保持窗口，便于看到提示信息"""
    try:
        if sys.stdin and sys.stdin.isatty():
            input("按回车键退出…")
    except Exception:
        pass


if __name__ == "__main__":
    import webbrowser
    main()



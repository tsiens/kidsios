#!/usr/bin/env python3
"""Interactive Windows installer for the prebuilt KidsIOS release."""
import functools
import hashlib
import http.server
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse
import urllib.request

RELEASE = Path(__file__).resolve().parent
CACHE = Path(os.environ.get("LOCALAPPDATA", str(Path.home()))) / "KidsIOS"
SERVER_DIR = CACHE / "packages"
PYTHON_PACKAGES = CACHE / "python"
INSTALL_DIR = None
RELEASE_API = "https://api.github.com/repos/tsiens/kidsios/releases/latest"
DOWNLOAD_PROXY = "https://gh-proxy.com/"
PACKAGES = (
    ("Substrate.deb", "8dc91a066f088632409fecf65613831b8d6802e3b799f2dc87563c3ea2ed06ca"),
    ("SafeMode.deb", "86515cb9f6832247dbeae8427b996099dc8759bb1ef1d719c293123f2f531ee1"),
    ("AppSyncUnified.deb", "0036f28fcbdb165d4f58968a237ca9fe7b6ed33fea25b9a5eb1fc141f6bf5a09"),
)
PAGE = """<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>小小手机安装</title><style>body{font:17px -apple-system,sans-serif;line-height:1.6;margin:20px;color:#333}a{display:block;padding:12px;margin:10px 0;background:#e9f5ff;border-radius:8px;color:#14589c}p{margin:10px 0}</style></head>
<body><h2>小小手机安装</h2><p>点下面的链接，用 Zebra 打开并安装。</p>
<p>先将前两项加入同一队列安装，再安装第三项和 KidsHome。已安装的组件可跳过。</p>
<a href="/Substrate.deb">1. Cydia Substrate</a><a href="/SafeMode.deb">2. Substrate Safe Mode</a>
<a href="/AppSyncUnified.deb">3. AppSync Unified</a>{kidshome}
<p>请确认软件包安装完成并已配置；按 Zebra 提示重启桌面。安装期间保持电脑窗口打开。</p></body></html>"""
server = None
release_tag = None
release_assets = None
release_lock = threading.Lock()


def ensure_latest_release():
    global release_tag, release_assets
    if release_tag is not None:
        return
    if INSTALL_DIR is None:
        raise RuntimeError("临时缓存未初始化，请重新启动助手。")
    print("正在查询 GitHub 最新正式 Release……")
    try:
        url = DOWNLOAD_PROXY + RELEASE_API + "?check=" + str(time.time_ns())
        request = urllib.request.Request(url, headers={"User-Agent": "KidsIOS-Windows-installer", "Accept": "application/vnd.github+json", "Cache-Control": "no-cache"})
        with urllib.request.urlopen(request, timeout=30) as response:
            release = json.load(response)
        tag = release["tag_name"]
        if not isinstance(tag, str) or not tag:
            raise ValueError("Release 缺少版本号")
        assets = {item["name"]: item for item in release["assets"]}
        for name in ("KidsIOS.ipa", "KidsHome.deb"):
            item = assets[name]
            url = item["browser_download_url"]
            parsed = urllib.parse.urlsplit(url)
            if parsed.scheme != "https" or parsed.netloc != "github.com" or not parsed.path.startswith("/tsiens/kidsios/releases/download/") or not parsed.path.endswith("/" + name):
                raise ValueError(f"{name} 的下载地址无效")
            expected = item.get("digest") or ""
            if not expected.startswith("sha256:") or len(expected) != 71:
                raise ValueError(f"{name} 缺少 SHA-256 校验值")
            size = item["size"]
            if not isinstance(size, int) or not 0 < size <= 100 * 1024 * 1024:
                raise ValueError(f"{name} 的文件大小无效")
        release_tag = tag
        release_assets = assets
        print(f"最新正式 Release：{tag}。")
    except (OSError, ValueError, KeyError, TypeError) as exc:
        release_tag = None
        release_assets = None
        raise RuntimeError(f"无法获取最新 Release：{exc}。请检查电脑网络后重试。") from exc


def download_asset(name):
    if name not in ("KidsIOS.ipa", "KidsHome.deb"):
        raise RuntimeError("未知安装包。")
    with release_lock:
        ensure_latest_release()
        target = INSTALL_DIR / name
        if target.is_file():
            return target
        item = release_assets[name]
        partial = target.with_name(name + ".part")
        print(f"正在下载 {release_tag} 的 {name}……")
        try:
            request = urllib.request.Request(DOWNLOAD_PROXY + item["browser_download_url"], headers={"User-Agent": "KidsIOS-Windows-installer"})
            digest = hashlib.sha256()
            count = 0
            with urllib.request.urlopen(request, timeout=30) as response, partial.open("wb") as output:
                while True:
                    chunk = response.read(1024 * 1024)
                    if not chunk:
                        break
                    count += len(chunk)
                    if count > item["size"]:
                        raise ValueError("文件超过预期大小")
                    digest.update(chunk)
                    output.write(chunk)
            if count != item["size"] or digest.hexdigest() != item["digest"][7:].lower():
                raise ValueError("下载不完整或 SHA-256 校验失败")
            partial.replace(target)
            return target
        except (OSError, ValueError) as exc:
            partial.unlink(missing_ok=True)
            raise RuntimeError(f"下载 {name} 失败：{exc}。请检查电脑网络后重试。") from exc


def prepare_official_packages():
    SERVER_DIR.mkdir(parents=True, exist_ok=True)
    for filename, expected in PACKAGES:
        source = RELEASE / "packages" / filename
        if not source.is_file():
            raise RuntimeError(f"未找到 packages/{filename}，请完整下载 windows 目录。")
        data = source.read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise RuntimeError(f"packages/{filename} 校验失败，请重新下载该文件。")
        target = SERVER_DIR / filename
        if not target.is_file() or hashlib.sha256(target.read_bytes()).hexdigest() != expected:
            target.write_bytes(data)
        print(f"已校验本地文件：{filename}")


class PackageHandler(http.server.SimpleHTTPRequestHandler):
    def allowed(self):
        filename = urllib.parse.urlsplit(self.path).path
        return filename in {"/Substrate.deb", "/SafeMode.deb", "/AppSyncUnified.deb", "/KidsHome.deb"}

    def send_index(self, body):
        kidshome = '<a href="/KidsHome.deb">4. KidsHome（点击后下载）</a>'
        content = PAGE.replace("{kidshome}", kidshome).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(content)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if body:
            self.wfile.write(content)

    def send_kidshome(self, body):
        try:
            path = download_asset("KidsHome.deb")
            with path.open("rb") as package:
                self.send_response(200)
                self.send_header("Content-Type", "application/octet-stream")
                self.send_header("Content-Length", str(path.stat().st_size))
                self.send_header("Content-Disposition", 'attachment; filename="KidsHome.deb"')
                self.end_headers()
                if body:
                    shutil.copyfileobj(package, self.wfile)
        except (OSError, RuntimeError) as exc:
            print(f"KidsHome 下载失败：{exc}")
            self.send_error(502, "Download failed; check the computer network and retry")

    def do_GET(self):
        path = urllib.parse.urlsplit(self.path).path
        if path == "/":
            self.send_index(True)
            return
        if path == "/KidsHome.deb":
            self.send_kidshome(True)
            return
        if not self.allowed():
            self.send_error(404)
            return
        super().do_GET()

    def do_HEAD(self):
        path = urllib.parse.urlsplit(self.path).path
        if path == "/":
            self.send_index(False)
            return
        if path == "/KidsHome.deb":
            self.send_kidshome(False)
            return
        if not self.allowed():
            self.send_error(404)
            return
        super().do_HEAD()

    def log_message(self, fmt, *args):
        pass


class PackageServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = False

    def server_bind(self):
        if hasattr(socket, "SO_EXCLUSIVEADDRUSE"):
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


def ensure_server():
    global server
    if server is not None:
        return server.server_port
    SERVER_DIR.mkdir(parents=True, exist_ok=True)
    handler = functools.partial(PackageHandler, directory=str(SERVER_DIR))
    for port in range(18765, 18776):
        try:
            server = PackageServer(("0.0.0.0", port), handler)
            break
        except OSError:
            continue
    if server is None:
        raise RuntimeError("无法启动本地服务：18765–18775 端口均不可用。")
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server.server_port


def addresses(port):
    ips = set()
    for item in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
        ip = item[4][0]
        if not ip.startswith(("127.", "169.254.")):
            ips.add(ip)
    if not ips:
        print("未找到局域网地址，请检查电脑网络。")
    for ip in sorted(ips):
        print(f"  http://{ip}:{port}")


def jailbreak():
    print("\n1. 用 USB 连接并信任 iPhone，使用 Sideloadly 签名安装 Socket。")
    print("2. 在手机设置的设备管理中信任开发者，打开 Socket，确认安装 Untether 并执行越狱。")
    print("3. 等待越狱完成。Socket 默认安装 Zebra；打开 Zebra 并按下方地址安装组件。")
    print(f"Socket 安装包：{RELEASE / 'packages' / 'Socket.ipa'}")
    print("Socket 安装指南：https://ios.cfw.guide/installing-socket/")
    print("Sideloadly 需另行下载安装：https://sideloadly.io/（不包含在 packages 中）")


def prerequisites():
    prepare_official_packages()
    port = ensure_server()
    print("\n手机和电脑连接同一局域网，用手机 Safari 打开以下地址：")
    addresses(port)
    print("\n在网页点选安装包，用 Zebra 安装；先将 Substrate 和 Safe Mode 加入同一队列，")
    print("一起安装，再安装 AppSync 和 KidsHome。确认软件包已完成配置。")
    print("不要强制跳过依赖；有错误时请先解决。保持本窗口打开，本地服务才会运行。")
    print("若手机打不开地址，请检查同一 Wi-Fi 和电脑防火墙。")


def python_environment():
    env = os.environ.copy()
    extra = [str(PYTHON_PACKAGES)]
    if env.get("KIDSIOS_PYTHON_PACKAGES"):
        extra.insert(0, env["KIDSIOS_PYTHON_PACKAGES"])
    if env.get("PYTHONPATH"):
        extra.append(env["PYTHONPATH"])
    env["PYTHONPATH"] = os.pathsep.join(extra)
    probe = subprocess.run([sys.executable, "-c", "import pymobiledevice3"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if probe.returncode:
        requirements = RELEASE / "requirements.txt"
        if not requirements.is_file():
            raise RuntimeError("未找到 requirements.txt，请完整下载 windows 目录。")
        print("首次使用 USB 安装：正在从 PyPI 安装 pymobiledevice3 到用户目录……")
        PYTHON_PACKAGES.mkdir(parents=True, exist_ok=True)
        result = subprocess.run([sys.executable, "-m", "pip", "install", "--target", str(PYTHON_PACKAGES), "-r", str(requirements)], env=env)
        if result.returncode:
            raise RuntimeError("安装 USB 工具失败，请检查 Python、pip 和网络。")
    return env


def install_ipa():
    ipa = download_asset("KidsIOS.ipa")
    print("\n请连接并解锁 iPhone，确认已信任电脑、越狱已启用且 AppSync 已安装。")
    print("请从 Microsoft Store 安装 iTunes，确保 Apple 移动设备驱动可用。")
    print("iTunes 下载：https://apps.microsoft.com/detail/9PB2MZ1ZMB1S")
    env = python_environment()
    cmd = [sys.executable, "-m", "pymobiledevice3"]
    result = subprocess.run(cmd + ["usbmux", "list"], env=env, text=True, encoding="utf-8", errors="replace", capture_output=True)
    try:
        devices = json.loads(result.stdout)
    except (ValueError, TypeError):
        raise RuntimeError("无法读取 USB 设备列表，请检查 Apple 驱动和信任状态。")
    devices = [d for d in devices if d.get("ConnectionType") == "USB"]
    if result.returncode or len(devices) != 1:
        raise RuntimeError(f"需要连接且仅连接一台 iPhone；目前识别到 {len(devices)} 台 USB 设备。")
    print("正在安装 KidsIOS；如已有旧版，将尝试直接覆盖……")
    result = subprocess.run(cmd + ["apps", "install", str(ipa)], env=env, text=True, encoding="utf-8", errors="replace", capture_output=True)
    output = result.stdout + "\n" + result.stderr
    print(output)
    if result.returncode or "Installation succeed" not in output:
        raise RuntimeError("安装未成功。若提示 application-identifier 不匹配，需先匹配旧版签名权限；不要卸载旧版。")
    print("USB 安装成功，请在手机上打开 KidsIOS。")


def run_menu():
    if sys.version_info < (3, 9):
        raise RuntimeError("需要 Python 3.9 或更高版本。")
    actions = {"1": install_ipa}
    while True:
        print("\n=== 小小手机 KidsIOS 安装助手 ===")
        print("1  USB 安装 KidsIOS\n0  退出")
        choice = input("请选择：").strip()
        if choice == "0":
            break
        if choice not in actions:
            print("请输入 0 或 1。")
            continue
        try:
            actions[choice]()
        except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
            print(f"\n操作未完成：{exc}")
        input("\n按回车返回菜单……")
def main():
    global INSTALL_DIR, SERVER_DIR, server, release_tag, release_assets
    with tempfile.TemporaryDirectory(prefix="kidsios-") as directory:
        INSTALL_DIR = Path(directory)
        SERVER_DIR = INSTALL_DIR / "packages"
        server = None
        release_tag = None
        release_assets = None
        try:
            jailbreak()
            prerequisites()
            try:
                with release_lock:
                    ensure_latest_release()
            except RuntimeError as exc:
                print(f"{exc}\n安装时会再次尝试；越狱指南仍可使用。")
            run_menu()
        finally:
            if server is not None:
                server.shutdown()
                server.server_close()
                server = None
            INSTALL_DIR = None
            release_tag = None
            release_assets = None


if __name__ == "__main__":
    main()

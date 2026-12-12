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
import threading
import urllib.parse

RELEASE = Path(__file__).resolve().parent
CACHE = Path(os.environ.get("LOCALAPPDATA", str(Path.home()))) / "KidsIOS"
SERVER_DIR = CACHE / "packages"
PYTHON_PACKAGES = CACHE / "python"
PACKAGES = (
    ("Substrate.deb", "8dc91a066f088632409fecf65613831b8d6802e3b799f2dc87563c3ea2ed06ca"),
    ("SafeMode.deb", "86515cb9f6832247dbeae8427b996099dc8759bb1ef1d719c293123f2f531ee1"),
    ("AppSyncUnified.deb", "0036f28fcbdb165d4f58968a237ca9fe7b6ed33fea25b9a5eb1fc141f6bf5a09"),
)
server = None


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

    def do_GET(self):
        if not self.allowed():
            self.send_error(404)
            return
        super().do_GET()

    def do_HEAD(self):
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


def addresses(port, filename):
    ips = set()
    for item in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
        ip = item[4][0]
        if not ip.startswith(("127.", "169.254.")):
            ips.add(ip)
    if not ips:
        print("未找到局域网地址，请检查电脑网络。")
    for ip in sorted(ips):
        print(f"  http://{ip}:{port}/{filename}")


def jailbreak():
    print("\n1. 用 USB 连接并信任 iPhone，使用 Sideloadly 签名安装 Socket。")
    print("2. 在手机设置的设备管理中信任开发者，打开 Socket，确认安装 Untether 并执行越狱。")
    print("3. 等待越狱完成。Socket 默认安装 Zebra；打开 Zebra，回本菜单选择 2。")
    print(f"Socket 安装包：{RELEASE / 'packages' / 'Socket.ipa'}")
    print("Socket 安装指南：https://ios.cfw.guide/installing-socket/")
    print("Sideloadly 官方网站：https://sideloadly.io/")


def prerequisites():
    prepare_official_packages()
    port = ensure_server()
    print("\n手机和电脑连接同一局域网，用 Safari 逐个打开以下地址，再选择 Zebra：")
    for label, filename in (("Cydia Substrate", "Substrate.deb"), ("Substrate Safe Mode", "SafeMode.deb"), ("AppSync Unified", "AppSyncUnified.deb")):
        print("\n" + label)
        addresses(port, filename)
    print("\n先将 Substrate 和 Safe Mode 加入同一 Zebra 队列，一起安装；再安装 AppSync。")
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
        print("首次使用 USB 安装：正在从 PyPI 安装 pymobiledevice3 到用户目录……")
        PYTHON_PACKAGES.mkdir(parents=True, exist_ok=True)
        result = subprocess.run([sys.executable, "-m", "pip", "install", "--target", str(PYTHON_PACKAGES), "pymobiledevice3"], env=env)
        if result.returncode:
            raise RuntimeError("安装 USB 工具失败，请检查 Python、pip 和网络。")
    return env


def install_ipa():
    ipa = RELEASE / "KidsIOS.ipa"
    if not ipa.is_file():
        raise RuntimeError("未找到 KidsIOS.ipa，请从 GitHub Release 下载并放到 windows 目录。")
    print("\n请连接并解锁 iPhone，确认已信任电脑、越狱已启用且 AppSync 已安装。")
    print("Windows 还需要已安装 Apple Mobile Device Support（例如 iTunes）。")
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


def install_kidshome():
    package = RELEASE / "KidsHome.deb"
    if not package.is_file():
        raise RuntimeError("未找到 KidsHome.deb，请从 GitHub Release 下载并放到 windows 目录。")
    SERVER_DIR.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(package, SERVER_DIR / "KidsHome.deb")
    port = ensure_server()
    print("\n请在手机 Safari 打开以下地址，选择 Zebra 安装 KidsHome：")
    addresses(port, "KidsHome.deb")
    print("按 Zebra 提示重启桌面后打开 KidsIOS；保持本窗口打开直到安装完成。")


def main():
    if sys.version_info < (3, 9):
        raise RuntimeError("需要 Python 3.9 或更高版本。")
    actions = {"1": jailbreak, "2": prerequisites, "3": install_ipa, "4": install_kidshome}
    while True:
        print("\n=== 小小手机 KidsIOS 安装助手 ===")
        print("1  Socket 越狱指南\n2  安装三个前置组件\n3  USB 安装 KidsIOS\n4  安装 KidsHome 插件\n0  退出")
        choice = input("请选择：").strip()
        if choice == "0":
            break
        if choice not in actions:
            print("请输入 0–4。")
            continue
        try:
            actions[choice]()
        except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
            print(f"\n操作未完成：{exc}")
        input("\n按回车返回菜单……")
    if server is not None:
        server.shutdown()


if __name__ == "__main__":
    main()

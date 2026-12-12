# 小小手机 · KidsIOS

把旧 iPhone 变成给小朋友使用的相机、相册和计算器。项目包含应用 **KidsIOS** 和管理 Home 键的越狱插件 **KidsHome**。应用支持拍照、录像、浏览和删除系统照片图库中的内容，以及中文语音计算器。

**[打开网页预览](https://tsiens.github.io/kidsios/)**

目前已在 **iPhone 5、iOS 10.3.4、Socket** 上试用。KidsIOS 编译为 armv7 和 arm64，最低目标为 iOS 10.0；KidsHome 当前只针对 **32 位 iOS 10** 构建，其他设备与版本没有经过验证。开机启动、锁屏和 Home 键行为依赖越狱及插件正常加载。

## 儿童模式

- 单击 Home 返回 KidsIOS 首页，双击、三击 Home 及下拉通知中心在儿童模式中受限。
- 长按 Home 使用系统锁屏；儿童模式下限制锁屏左右滑动、上滑控制中心和下拉通知，密码页的紧急拨号入口也被禁用。按 Home 唤醒后遵循系统解锁流程；系统密码是否启用由用户自行选择。
- 在计算器按「清空」，输入 `9527`，然后在 3 秒内单击 Home，进入系统桌面。再次打开 KidsIOS 恢复儿童模式。
- 系统启动完成并解锁后，插件尝试打开 KidsIOS。插件未加载、应用无响应或越狱未激活时，行为可能回退到系统桌面。

## 首次准备 iPhone 5

以下步骤针对本项目已试用的 iOS 10.3.4 环境。请先备份，并确认设备和系统版本适用于所选越狱工具。Socket 和三个前置组件由各自作者维护，原始文件位于 `windows/packages/`。

下载仓库的 `windows/` 目录，保留 `packages/` 子目录和 `requirements.txt`。双击 `KidsIOS.cmd` 后，助手显示越狱指南、启动网页服务并通过 gh-proxy.com 查询 GitHub 最新正式 Release。点击网页中的 KidsHome 或选择 USB 安装 KidsIOS 时，才通过该代理下载对应文件到临时目录，并按 Release 元数据中的 SHA-256 校验；退出时关闭服务并清除缓存，下载失败可检查电脑网络后重试。无需自行编译。GitHub 网页不提供单独下载整个目录的按钮；可以下载仓库源码 ZIP 后取出 `windows/`，也可以逐个下载该目录中的文件。助手需要 Windows、Python 3.9 或以上，以及从 [Microsoft Store 安装 iTunes](https://apps.microsoft.com/detail/9PB2MZ1ZMB1S) 提供 Apple 移动设备驱动。越狱操作与 Zebra 确认仍需在手机上完成。

USB 安装所需的 Python 包列在 [`windows/requirements.txt`](windows/requirements.txt)：`pymobiledevice3`，其依赖由 pip 自动安装。首次选择 USB 安装时，助手会按这份文件安装到当前用户目录；也可以在 `windows` 目录手动运行：

```powershell
py -3 -m pip install -r requirements.txt
```

安装 iTunes 后用 USB 连接并解锁 iPhone，在手机上选择信任电脑。如助手无法识别设备，先检查 iTunes 能否识别设备以及 Apple 移动设备驱动是否正常。

1. 从 [Sideloadly 官网](https://sideloadly.io/)下载安装工具（未包含在 `windows/packages/`），使用 Apple ID 签名安装 [Socket](https://github.com/staturnzz/socket/releases)，按其[安装指南](https://ios.cfw.guide/installing-socket/)完成越狱。Socket 默认安装 Zebra；如已出现 Zebra，无需重复安装。
2. 打开 Zebra，检查并安装下面三个前置 DEB：
   - [Cydia Substrate 0.9.6301](https://apt.saurik.com/debs/mobilesubstrate_0.9.6301_iphoneos-arm.deb)。
   - [Substrate Safe Mode 0.9.6001](https://apt.saurik.com/debs/com.saurik.substrate.safemode_0.9.6001_iphoneos-arm.deb)。
   - [AppSync Unified 官方发布页](https://github.com/akemin-dayo/AppSync/releases/tag/116.0)中的 `iphoneos-arm` 版本（iOS 10 的 rootful 越狱）。
3. 在手机 Safari 打开助手显示的短地址，点选安装包并用 Zebra 打开。**先将 Substrate 和 Safe Mode 加入同一队列安装，再安装 AppSync Unified 和 KidsHome**；不要强制跳过依赖，确认软件包已完成配置。若已有兼容组件，先检查已安装版本和冲突提示。遇到依赖错误，先解决错误再继续。
4. 在安装助手选择 1，通过 USB 安装 `KidsIOS.ipa`。按提示重启桌面，首次启动时授予相机、麦克风和照片权限。
5. 测试 Home 返回、`9527` 退出、锁屏唤醒、录像和相册。确认正常后再停用引导式访问。重启手机后也应检查越狱、AppSync 和 KidsHome 是否已加载。

AppSync 用于已越狱设备上安装伪签名 IPA；Socket 自身首次安装通常仍需正常 Apple 签名。若旧版应用由其他签名方式安装，直接覆盖可能因 `application-identifier` 不一致被拒绝。应先检查签名权限并做好数据备份，**不要为了解决覆盖失败而直接卸载应用**。

## 日常使用设置

- 在「设置 → 声音」中关闭 **「用按钮调整」**，防止音量键修改铃声和提醒音量；在 KidsIOS 播放视频或计算器播报时，可用音量键调整媒体音量。iOS 在没有媒体播放时显示的音量类型可能不同。
- 完成越狱、安装和配置后，建议开启**飞行模式**以减少无线通信耗电。需要联网更新时，可以临时关闭飞行模式，或在飞行模式下单独开启 Wi‑Fi。

## 构建

GitHub Actions 在 Ubuntu 运行机上安装 Theos、Linux iOS 工具链与 iPhoneOS 10.3 SDK，再运行 `bash scripts/build-ci.sh`。生成的 IPA 是 ldid 伪签名包，不包含 Apple 证书或描述文件；未越狱设备需要另外进行有效的 Apple 签名。

输出：

- `dist/KidsIOS.ipa`：应用，armv7 + arm64。
- `dist/KidsHome.deb`：iOS 10 的 armv7 SpringBoard 插件。

USB 安装可以使用 `pymobiledevice3` 或 `ideviceinstaller`，设备需要解锁并信任电脑。使用 `pymobiledevice3` 的示例：

```bash
python -m pymobiledevice3 apps install dist/KidsIOS.ipa
```

覆盖已安装版本时须先确认应用标识权限匹配；此仓库的默认伪签名权限不会包含个人 Apple Team ID。

## 网页预览

直接打开[在线预览](https://tsiens.github.io/kidsios/)，或下载后打开 [`docs/index.html`](docs/index.html)。它是包含素材的单 HTML；屏幕下方的圆形按钮模拟 Home 键。

修改设计后，在带有 Pillow 和微软雅黑字体的 Windows 环境运行 `python design/build_preview.py`，会重新生成单 HTML 和应用图标资源。构建 App 本身直接使用仓库内已有的资源，不需要在 Linux 构建器中重新生成图片。

## GitHub Actions 与发布

`.github/workflows/build-release.yml` 是唯一的自动构建和发布工作流：推送任意 tag 会触发一个运行，运行名称使用 tag 名称，同时构建并上传 IPA 和 DEB。tag 必须是带正文的 annotated tag；GitHub Release 标题使用 tag 名称，正文直接来自该 tag 的完整正文。也可以手动运行工作流仅构建并下载 artifacts，不发布 Release。

发布前先检查即将提交的内容、commit 文案以及相对于上一个 tag 的 annotated tag 正文；确认后再提交、打 tag 和推送。不要把 `.env`、私钥、证书、描述文件、手机日志、生成的安装包或个人构建配置提交到仓库。Release 文件是构建产生的伪签名包，不包含 Apple 开发者证书。

## 项目结构

- `App/`：Objective-C 应用代码。
- `Resources/`：应用属性和音效。
- `KidsHome/`：SpringBoard 插件、依赖与打包配置。
- `design/`：预览源码、绘图脚本和应用共用的图标素材。
- `docs/`：可直接打开或发布到 GitHub Pages 的单文件预览。
- `scripts/`：构建、安装及设备辅助脚本。
- `windows/`：Windows 安装助手、使用说明及第三方原始安装文件。
- `tests/`：工作区检查。
- `Makefile`：App 打包配置。
- `dist/`、`packages/`、`cache/`、`work/`：本地产物或缓存，不提交。

本项目尚未指定开源许可证；公开发布及再分发前，请确定项目许可并核查使用素材和字体的再分发权限。第三方工具和 SDK 适用各自的许可。

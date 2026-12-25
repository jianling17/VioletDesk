# VioletDesk

> [!IMPORTANT]
> **VioletDesk（基于 RustDesk 1.5.5 的修改版本 / Modified Derivative of RustDesk 1.5.5）**
>
> - 本项目基于上游 [RustDesk 1.5.5](https://github.com/rustdesk/rustdesk) 开源仓库修改而来，保留上游作者版权与提交历史，继续按 **GNU AGPL-3.0**（见根目录 [LICENCE](LICENCE)）开源发布，**与 RustDesk 官方无隶属、合作或背书关系**。
> - **源码仓库**：<https://github.com/jianling17/VioletDesk> · **主页**：<https://v1olet.top>
> - **最近修改日期**：2026-12-25（详见 [docs/violetdesk/THIRD_PARTY.md](docs/violetdesk/THIRD_PARTY.md)）
> - 本软件按“原样（AS IS）”提供，不附带任何明示或默示担保。

**VioletDesk** 是一款面向日常办公与跨网远程协作的开源远程桌面客户端（当前重点打磨 Android 纯主控端 + 自建私有中继体验）。核心目标：**在家局域网直连低延迟，出门同一套软件自动无缝切换自建私有中继，手机纯触控也能顺手办公**。

---

## 核心特性（Android v0.1）

### 1. 同网直连 + 私有中继无缝一体
- **单设备智能路由绑定**：可为同一台电脑绑定「远程 ID + 局域网直连 IP + 备注名」。连接时自动在 450 ms 内轻量探测局域网端口（默认 TCP `21118`），在家直连、出门自动回退远程 ID 走自建私有中继。
- **零门槛局域网发现**：首页直出「上次连接」一键重连、「同网直连」自动 UDP 广播扫描及手动 IP 直连入口。
- **私有中继全套工具**：内置暗紫风格「私有中继服务器配置」弹窗（兼容 `hbbs`/`hbbr` 配置串剪贴板一键导入导出、扫码导入）、**端口体检**（TCP 21115–21117 / UDP 21116 / NAT 回环识别）与一键 **Docker Compose 部署模板**。
- **实时连接质量浮标**：远控画面顶部与抽屉内实时展示 `直连 / 中继`、加密锁标识、RTT 延迟（ms）、FPS、编码器与码率，支持点击展开、拖动位置与开关隐藏。

### 2. 手机纯触控办公体验
- **触屏直控 / 触摸板指针双模**：
  - 触摸板指针默认固定线性速度（可选 S 型动态加速），支持 50%–250% 灵敏度微调、单指零延迟轻拍、180 ms 短按拖拽、三指按住拖移与三指左右轻扫切窗（`Alt + Tab`）。
  - 触屏直控与触摸板统一支持**双指同向滑动自然滚轮 + 惯性**（自动避让系统三指截屏）、**双指反向张合缩放画面**、**锁定画布后强制双指滚动**。
- **自定义双侧胶囊边栏 + 贴边控制抽屉**：
  - 左右三条杠把手支持 200 ms 长按上下自由停靠，左右边栏可同时展开、支持在「侧边栏设置」自由分配按键。
  - 右侧把手默认短按直达贴边窄抽屉（宽 248–296 dp，紧贴点击侧，不遮挡主画面），集成操控切换、文件传输、一键发送剪贴板、画质/比例/编解码切换与 Violet 风格「更多远控动作」。
- **悬浮鼠键板**：触摸板模式下可选显示可自由拖拽的 `L / R / M` 鼠标键与**物理鼠标方向滚轮条**（带实时滑块跟随与回弹动画），支持双指按住拖移和横竖屏独立布局保存。
- **自定义悬浮快捷键映射**：内置「日常办公」「终端与代码」「文档与演示」三套预设，与双侧边栏/悬浮鼠键共存，支持自由增删按键、长按拖拽、屏幕比例归一化 JSON 导入导出及离场/切后台自动释放防卡键。
- **手机 / 平板自适应屏幕方向**：手机端进软件默认竖屏、进入远控默认横屏（支持横屏/竖屏/自动旋转切换）；平板端全程自适应。

### 3. 极简纯主控设计与离线定位
- 独立 Android 包名 `top.v1olet.violetdesk`，可与原版 RustDesk 并存安装。
- 彻底精简移动端用不到的账号登录、云端地址簿、被控端后台驻留、聊天与语音通话模块，并移除无障碍服务、悬浮窗被控与 `RECORD_AUDIO` 等多余权限。

---

## 路线图

- [x] **Slice 1**：独立包名、VioletDesk 全面 UI 接管、局域网扫描与修饰键安全释放
- [x] **Slice 2**：私有中继配置与端口体检、Docker Compose 部署模板、同设备局域网/中继智能路由与连接状态浮标
- [x] **Slice 3**：触屏/触摸板双指手势、贴边控制抽屉、物理方向悬浮鼠键板与自定义悬浮快捷键映射 MVP
- [ ] **Slice 4（规划中）**：Windows 被控端按手机比例拉起虚拟屏、DPI 缩放保存/还原与异常断开防永久黑屏回滚

---

## 开发与增量构建说明

详细工具链与环境校验请参考：
- [docs/violetdesk/ENVIRONMENT.md](docs/violetdesk/ENVIRONMENT.md)
- [docs/violetdesk/BASELINE.md](docs/violetdesk/BASELINE.md)
- [docs/violetdesk/TEST-PLAN.md](docs/violetdesk/TEST-PLAN.md)
- [docs/violetdesk/THIRD_PARTY.md](docs/violetdesk/THIRD_PARTY.md)

### Android 纯 Flutter 增量构建（复用已编译的 Rust `.so`）

当仅修改 `flutter/` 下的 Dart/UI 代码时，无需重跑 Rust Cargo 交叉编译，直接增量构建 `arm64-v8a` APK：

```powershell
cd flutter
flutter analyze --no-fatal-infos
flutter test test/violet_*.dart test/android_*_test.dart test/capsule_sidebar_test.dart
flutter build apk --debug --target-platform android-arm64 --split-per-abi
```

---

<details>
<summary>上游 RustDesk 1.5.5 架构与完整源码构建参考（Upstream Reference）</summary>

### File Structure

- **`libs/hbb_common`**: config, tcp/udp wrapper, and shared protocol utilities
- **`libs/base`**: protobuf, file transfer fs helpers, keyboard and platform utilities
- **`libs/scrap`**: screen capture and video codecs
- **`libs/enigo`**: platform specific keyboard/mouse control
- **`libs/clipboard`**: file copy and paste implementation for Windows, Linux, macOS
- **`src/server`**: audio/clipboard/input/video services, and network connections
- **`src/client.rs`**: start a peer connection
- **`src/rendezvous_mediator.rs`**: communicate with `hbbs`/`hbbr` rendezvous/relay servers
- **`src/platform`**: platform specific code
- **`flutter`**: Flutter UI for desktop and mobile (VioletDesk customization lives mainly under `flutter/lib/violet/` and `flutter/lib/mobile/`)

### Raw Rust + vcpkg Build Steps

- Prepare Rust toolchain, C++ build tools, and [vcpkg](https://github.com/microsoft/vcpkg) (`VCPKG_ROOT`):
  - Windows: `vcpkg install libvpx:x64-windows-static libyuv:x64-windows-static opus:x64-windows-static aom:x64-windows-static`
  - Linux/macOS: `vcpkg install libvpx libyuv opus aom`
- Build with Flutter + Cargo following [upstream build docs](https://rustdesk.com/docs/en/dev/build/).

</details>

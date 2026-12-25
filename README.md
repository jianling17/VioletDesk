# VioletDesk · Violet 远程

<p align="center">
  <strong>基于 RustDesk 1.5.5 二次开发的跨平台远程桌面客户端</strong><br>
  <strong>Cross-platform remote desktop client built on RustDesk 1.5.5</strong><br><br>
  <a href="#中文说明">中文说明</a> •
  <a href="#english">English</a> •
  <a href="docs/violetdesk/BASELINE.md">构建基线 / Baseline</a> •
  <a href="docs/violetdesk/ENVIRONMENT.md">开发环境 / Environment</a> •
  <a href="docs/violetdesk/THIRD_PARTY.md">许可与合规 / License</a>
</p>

> [!CAUTION]
> **滥用免责声明 / Misuse Disclaimer**  
> 本项目仅用于合法的远程协作、设备维护与技术研究。严禁将 VioletDesk 用于未经授权的访问、控制、隐私侵犯或其他违法违规行为；由此产生的任何后果由使用者自行承担。  
> This project is intended strictly for authorized remote access, maintenance, and research. Unauthorized access, control, or privacy invasion is strictly prohibited.

---

## 中文说明

### 命名与定位

| 项目 | 说明 |
| --- | --- |
| 仓库与工程名 | **VioletDesk**（全端统一品牌名） |
| Android 中文显示名 | **Violet 远程** |
| Android 目标包名 | `top.v1olet.violetdesk`（规划与原版 RustDesk 共存） |
| 上游源码基线 | [RustDesk 1.5.5](https://github.com/rustdesk/rustdesk)（提交 `c8fcee54fa301850cbe22190e0c2dc38ba4f67bf`） |
| 开源许可证 | **AGPL-3.0**（完整保留上游版权与贡献历史，见 [`LICENSE`](LICENSE)） |

### 项目目标与开发方向

VioletDesk 在保留 RustDesk 核心引擎（Rust FFI、编解码、传输与自建中继能力）的前提下，重点重做移动端交互与界面体验：

- **独立移动端 UI 接管**（功能分支开发中，尚未合入 `main`）：统一采用深空灰 + 紫罗兰设计语言，重做主控台、分组设置、被控服务、设备列表、会话消息与扫码等页面。
- **类 macOS / UU远程 操控体验**（功能分支开发中，尚未合入 `main`）：优化相对触控板指针曲线、三指拖移、自然滚动与惯性、双指缩放平移、三指横扫切窗以及悬浮快捷组合键条。
- **可复现的基线与工具链**：记录 Windows x64 与 Android `arm64-v8a` 的完整依赖、构建步骤和校验哈希，便于持续迭代与合规分发。

> 当前 `main` 分支保持为可复现的 **RustDesk 1.5.5 基线 + 工程化文档与检查脚本**；上述 UI 与交互改造在独立功能分支开发验证后按切片合入。

### 分支结构

| 分支 | 用途 |
| --- | --- |
| `main` | VioletDesk 基线分支：构建记录、环境检查脚本、合规文档与项目说明 |
| `upstream-sync` | 同步上游 RustDesk `1.5.5` 源码（`c8fcee54f`），保持只读跟踪 |
| 功能分支（如 `feat/*`） | 独立开发移动端 UI 接管、胶囊侧边栏与手势交互，验证通过后合入 |

### 文档导航

- [构建基线记录 (`BASELINE.md`)](docs/violetdesk/BASELINE.md)：Windows x64 与 Android `arm64-v8a` 基线构建结果、体积与 SHA-256 校验。
- [开发环境与工具链 (`ENVIRONMENT.md`)](docs/violetdesk/ENVIRONMENT.md)：固定版本依赖与 Windows 主机交叉构建说明。
- [测试与验收计划 (`TEST-PLAN.md`)](docs/violetdesk/TEST-PLAN.md)：真机、网络与中继验收清单（配置示例见 [`test-relay.env.example`](docs/violetdesk/test-relay.env.example)）。
- [第三方组件与合规基线 (`THIRD_PARTY.md`)](docs/violetdesk/THIRD_PARTY.md)：依赖锁文件依据、AGPL-3.0 义务及敏感信息隔离规范。
- 上游 RustDesk 原始中文说明：[`docs/README-ZH.md`](docs/README-ZH.md)

### 环境检查与构建指引

在 Windows PowerShell 中检查本机工具链（具体参数与依赖安装详见 [`ENVIRONMENT.md`](docs/violetdesk/ENVIRONMENT.md) 和 [`BASELINE.md`](docs/violetdesk/BASELINE.md)）：

```powershell
# 仅检查工具链
.\scripts\violetdesk\check-environment.ps1 -SkipDependencies

# Windows x64 可移植版基线构建
.\.venv\Scripts\python.exe .\build.py --portable --flutter --skip-portable-pack --hwcodec --vram

# Android arm64-v8a 调试包构建（需先按基线文档准备原生依赖与 .so）
cd flutter
flutter build apk --debug --target-platform android-arm64 --split-per-abi
```

### 合规与隐私说明

- 本仓库不保存真实服务器 IP、域名、密钥、账号密码或签名证书。
- 分发修改后的二进制文件时，请严格遵循 AGPL-3.0 条款，同步提供对应源码与构建说明。

---

## English

### Overview & Naming

**VioletDesk** (Chinese mobile display name: **Violet 远程**) is a cross-platform remote desktop fork based on **[RustDesk 1.5.5](https://github.com/rustdesk/rustdesk)** (`c8fcee54fa301850cbe22190e0c2dc38ba4f67bf`).

- **Brand / Repository**: `VioletDesk` (unified across desktop and mobile)
- **Android Chinese Display Name**: `Violet 远程`
- **License**: **AGPL-3.0** — upstream copyrights, commit history, and [`LICENSE`](LICENSE) are preserved.

### Direction

VioletDesk keeps RustDesk's headless Rust engine (networking, codecs, FFI, and self-hosted relay support) while redesigning the mobile client experience:

- **Mobile UI Takeover** *(in active development on feature branches, not yet merged into `main`)*: a unified dark slate + violet theme covering the dashboard, grouped settings, host/service control, devices, chat, and QR scanner.
- **Refined Trackpad & Remote Controls** *(in active development on feature branches)*: macOS/UU-style relative trackpad acceleration, three-finger drag, natural scrolling with inertia, pinch-to-zoom, three-finger swipe window switching, and a floating modifier/shortcut bar.
- **Reproducible Baselines**: documented toolchains, dependency locks, build commands, and checksums for Windows x64 and Android `arm64-v8a`.

### Branch Layout

- `main`: reproducible RustDesk 1.5.5 baseline, VioletDesk docs, and environment check scripts.
- `upstream-sync`: clean mirror of upstream RustDesk `1.5.5` (`c8fcee54f`).
- `feat/*`: feature branches for UI takeover and mobile remote-control interactions.

### Documentation

- [`docs/violetdesk/BASELINE.md`](docs/violetdesk/BASELINE.md) — Windows x64 & Android `arm64-v8a` baseline build logs and SHA-256 hashes.
- [`docs/violetdesk/ENVIRONMENT.md`](docs/violetdesk/ENVIRONMENT.md) — Pinned toolchains and cross-compilation notes.
- [`docs/violetdesk/TEST-PLAN.md`](docs/violetdesk/TEST-PLAN.md) — Device and relay validation checklist.
- [`docs/violetdesk/THIRD_PARTY.md`](docs/violetdesk/THIRD_PARTY.md) — Dependency sources, AGPL-3.0 compliance, and secrets policy.
- Original upstream README (EN / ZH): [`docs/README-ZH.md`](docs/README-ZH.md) | [rustdesk/rustdesk](https://github.com/rustdesk/rustdesk)

### Quick Environment Check

```powershell
.\scripts\violetdesk\check-environment.ps1 -SkipDependencies
```

See [`docs/violetdesk/BASELINE.md`](docs/violetdesk/BASELINE.md) for full Windows and Android build instructions.

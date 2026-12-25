# VioletDesk · Violet 远程

<p align="center">
  <strong>UU 远程的移动操控体验 + RustDesk 1.5.5 私有中继二合一</strong><br>
  <strong>Mobile-first remote desktop combining smooth touch/trackpad UX with RustDesk 1.5.5 self-hosted relay</strong><br><br>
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
| Android 独立包名 | `top.v1olet.violetdesk`（可与原版 RustDesk 共存） |
| 核心定位 | **在家局域网免账号直连，出门同一套软件自动走私有中继** |
| 上游源码基线 | [RustDesk 1.5.5](https://github.com/rustdesk/rustdesk)（提交 `c8fcee54fa301850cbe22190e0c2dc38ba4f67bf`） |
| 开源许可证 | **AGPL-3.0**（完整保留上游版权与贡献历史，见 [`LICENSE`](LICENSE)） |

### 四大核心方向

VioletDesk 保留 RustDesk 成熟稳定的 Rust 核心引擎（FFI、编解码、打洞与私有中继），聚焦日常办公与跨网移动远控体验：

1. **同一套软件无感衔接**：在家同一 Wi‑Fi 下免账号自动发现局域网直连，出门切蜂窝网络自动走自建私有中继，无需在不同软件之间来回切换。
2. **零套娃配置与自建体检**：内置一键配置串导入/扫码导入、自建中继端口体检（TCP 21115–21117 / UDP 21116 与 NAT 回环识别）以及一键生成 `docker-compose.yml` 与防火墙放行模板。
3. **手机纯触控高效办公**：独立深空灰 + 紫罗兰移动 UI、左右自动收起胶囊边栏、类 macOS / UU 远程触控板（S 型加速、三指拖移、自然滚动惯性、双指缩放平移、三指横扫切窗）与全生命周期修饰键安全释放。
4. **虚拟屏断开必回滚（规划中）**：后续在 Windows 端实现按手机比例拉起虚拟屏、DPI 缩放自动还原及崩溃/断连防黑屏保护。

### 开发进展与分支结构

| 分支 | 用途与当前进展 |
| --- | --- |
| `main` | VioletDesk 基线分支：构建记录、环境检查脚本、合规文档与项目说明 |
| [`feat/android-capsule-sidebar`](../../tree/feat/android-capsule-sidebar) | **当前主力开发分支**：已完成 Android 全量 Violet UI 接管、UU 远程/macOS 触控板手势、切片 1（局域网主动发现 + IP 直连 + 修饰键安全释放 + 触觉反馈）与切片 2（首页直出同网发现 + 自建中继端口体检与一键 Docker Compose 模板） |
| `upstream-sync` | 同步上游 RustDesk `1.5.5` 源码（`c8fcee54f`），保持只读跟踪 |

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

# Android arm64-v8a 调试包增量构建（复用已编好的 jniLibs .so）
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
- **Android Package ID**: `top.v1olet.violetdesk` (coexists cleanly with upstream RustDesk)
- **License**: **AGPL-3.0** — upstream copyrights, commit history, and [`LICENSE`](LICENSE) are preserved.

### Product Focus

VioletDesk pairs RustDesk's proven Rust core (codecs, P2P punching, and self-hosted relay) with a redesigned mobile control experience:

1. **One App for Home & Away**: zero-account LAN discovery and direct IP connections on home Wi‑Fi, seamlessly falling back to your self-hosted private relay on cellular networks.
2. **Zero-Friction Self-Hosted Relay Setup**: built-in clipboard/QR config import, port health check (`TCP 21115–21117` / `UDP 21116`), NAT hairpin/loopback diagnostics, and one-tap `docker-compose.yml` + firewall templates.
3. **Touch-First Mobile Productivity**: dark slate + violet UI takeover, collapsible dual capsule sidebars, macOS/UU-style trackpad (S-curve acceleration, three-finger drag, natural scroll momentum, pinch-to-zoom, three-finger swipe `Alt+Tab`), and lifecycle-safe modifier key release.
4. **Safe Virtual Display Rollback *(Planned)***: aspect-ratio-matched Windows virtual display with DPI restoration and disconnect/crash rollback safety.

### Branch Layout

- `main`: reproducible RustDesk 1.5.5 baseline, VioletDesk docs, and environment check scripts.
- [`feat/android-capsule-sidebar`](../../tree/feat/android-capsule-sidebar): active Android development branch containing the full Violet UI takeover, trackpad & capsule sidebars, LAN discovery, modifier safety, and relay diagnostics + Docker templates.
- `upstream-sync`: clean mirror of upstream RustDesk `1.5.5` (`c8fcee54f`).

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

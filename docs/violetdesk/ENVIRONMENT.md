# VioletDesk 开发环境与基线

本文记录 Android 控制端和 Windows 被控端开发环境的实际状态。产品功能尚未开始；所有软件版本按 RustDesk 上游基线固定。

## 上游基线

| 项目 | 固定值 |
| --- | --- |
| 上游项目 | `rustdesk/rustdesk` |
| 稳定版本 | `1.5.5`，2026-12-08 发布 |
| 基线提交 | `c8fcee54fa301850cbe22190e0c2dc38ba4f67bf` |
| 自有仓库 | <https://github.com/jianling17/VioletDesk> |
| 默认与功能分支 | `main` |
| 只读上游同步分支 | `upstream-sync`，指向基线提交 |
| `upstream` 远程 | `https://github.com/rustdesk/rustdesk.git`，推送地址设为 `DISABLED` |

`main` 从 `upstream-sync` 的同一提交开始。上游合并只先进入 `upstream-sync`，验证后再合入 `main`。

## 已安装的工具链

下列版本来自 1.5.5 的 `.github/workflows/flutter-build.yml`、`bridge.yml` 和项目依赖清单，不跟随各工具的最新稳定版。

| 组件 | 本机版本或位置 | 用途 |
| --- | --- | --- |
| Rust | `1.75.0-x86_64-pc-windows-msvc`，`%USERPROFILE%\.cargo\bin` | Windows 与 Android Rust 核心 |
| Rust Android target | `aarch64-linux-android` | Android arm64-v8a |
| cargo-ndk | `3.1.2` | Android 交叉编译 |
| Flutter | `3.24.5`，`C:\Users\20732\sdk\flutter` | Windows 与 Android Flutter 界面 |
| JDK | Microsoft OpenJDK `17.0.21.1`，`C:\Users\20732\sdk\jdk17\jdk-17.0.21.1+2` | Gradle；Android Studio 自带的 JDK 25 不用于该基线 |
| Android SDK | `C:\Users\20732\AppData\Local\Android\Sdk`，platform 36 | 上游 `compileSdkVersion 36`、`targetSdkVersion 36`、`minSdkVersion 22` |
| Android NDK | `28.2.13676358`，即 r28c | 与现有 NDK 29 并排安装 |
| vcpkg | 源码提交 `9e593bb18ea69cc5095e012465dcd675a822ed0d`，工具 `2026-07-27`，`C:\Users\20732\vcpkg-fixed\vcpkg-9e593bb18ea69cc5095e012465dcd675a822ed0d` | 原生编码与媒体依赖 |
| Visual Studio Build Tools | 2026 `18.10.12217.157`，MSVC x64 `14.51.36231`，Windows SDK `10.0.26100.0`，CMake `4.3.1-msvc1` | Rust MSVC 与 C++ 依赖 |
| Python | `3.12.15`，项目 `.venv` | 运行上游 `build.py`，不使用系统 Python 3.14 |
| Git | `2.55.0.windows.5` | 上游同步与版本管理 |
| LLVM/libclang | `15.0.6`，`C:\Users\20732\sdk\llvm-15.0.6\bin` | FFI 桥接的 `ffigen` 需要；`LIBCLANG_PATH` 指向 bin |
| 桥接生成工具 | `cargo-expand 1.0.95` 与 `flutter_rust_bridge_codegen 1.80.1` | 仅生成本地构建所需的忽略文件，不在功能提交中提交生成结果 |

用户环境变量 `JAVA_HOME`、`VCPKG_ROOT`、`ANDROID_HOME`、`ANDROID_SDK_ROOT`、`LIBCLANG_PATH` 和所需 PATH 已写入当前 Windows 用户。新开的终端会自动继承；已有终端需要重新打开。

Flutter 3.24.5 的 SDK 应用了两个本机兼容补丁：上游 CI 要求的 `dropdown_menu` 过滤补丁，以及 [flutter_visual_studio_18.diff](../../scripts/violetdesk/patches/flutter_visual_studio_18.diff)。后者只让 Flutter 工具把 Visual Studio 生成器映射为 `Visual Studio 18 2026`，以匹配本机已安装的 Build Tools 2026；它不修改 VioletDesk/RustDesk 源码。补齐脚本会检查补丁是否已应用，并在需要时重建 Flutter 工具快照。

NDK r28c 的 `windows-x86_64/bin/as.exe` 是本机添加的 `clang.exe` 硬链接。上游 AOM 在非 Windows 目标分支按 Unix 名称调用 `as`，而 Windows NDK 没有该文件名；硬链接让 CMake 使用 NDK 自带的 Clang 集成汇编器，不改变 NDK 二进制内容。

RustDesk 的上游 Android CI 运行在 Ubuntu。Windows 主机交叉构建还需处理三类只影响构建脚本的差异：Rust 构建脚本中的 `cfg(windows)` 按主机判断而误编 Windows 源文件；`libsodium-sys 0.2.7` 在 Windows 主机上跳过为 Android 编译内置库；cargo-ndk 3.1.2 的 Windows 包装器会传递反斜杠和重复目标参数。本机使用 API 21 的 NDK Clang 直接交叉编译，并从 libsodium 1.0.22 源码构建 API 21 静态库，最终没有修改或依赖这些差异生成不同功能的 Android 源码。重跑构建前应参考 [BASELINE.md](BASELINE.md) 的命令和产物记录，不能把仅在 Linux 主机成立的脚本行为直接套到 Windows。

## 检查与补齐

在仓库根目录运行：

```powershell
pwsh -File scripts/violetdesk/check-environment.ps1
```

脚本检查版本、上游分支、编译器、Android 与 Windows 原生依赖状态，任何必需项缺失时返回非零退出码。只检查工具链时加 `-SkipDependencies`。

在另一台 Windows 开发机上，可先运行补齐脚本。它只安装缺失组件，不覆盖已有 Flutter、JDK、vcpkg 或 `.venv`：

```powershell
pwsh -File scripts/violetdesk/bootstrap-environment.ps1
```

该脚本要求机器已有 Git、Android Studio/Android SDK 命令行工具、Visual Studio Build Tools 的 MSVC 组件以及 `uv`。它不会下载真机、VPS 凭据或任何生产密钥。

## 依赖与构建

Windows x64 使用 `x64-windows-static` triplet；Android 首轮只构建 `arm64-v8a`，对应 vcpkg triplet `arm64-android`。依赖由仓库根目录的 `vcpkg.json` 决定，并锁定到上表的 vcpkg 提交。

Android 依赖脚本还要求把 NDK 的 `toolchains\llvm\prebuilt\windows-x86_64\bin` 放在 `PATH` 前部，以便 AOM 找到 `as.exe`。这是 Windows 主机交叉构建 Android 时相对上游 Ubuntu CI 的必要差异。

构建命令、实际产物和校验值记录在 [BASELINE.md](BASELINE.md)。验收步骤见 [TEST-PLAN.md](TEST-PLAN.md)。
